# Architecture

This document explains how Pentimo is put together and where new code belongs.
For the product concept see the "Pentimo – Konzept" document; decisions are
recorded in [decisions/](decisions/).

## Overview

Pentimo is a native SwiftUI app using **MVVM**:

```
View (SwiftUI)  ──reads/acts──▶  ViewModel (@Observable)  ──uses──▶  Service protocol
                                                                       ▲
                                                     System implementation (AVFoundation, PhotoKit …)
                                                     Test double / preview double
```

- **Views** describe the UI only. They hold no business logic and talk to their view model.
- **View models** are `@Observable` classes. They hold screen state, format text for
  display and call services. They never import AVFoundation, Photos or CoreLocation.
- **Services** wrap every kind of system access behind a protocol:
  camera, photo library, location and storage (weather follows with a paid developer account).
  The `System…` types are the real implementations; tests use doubles from
  `PentimoTests/TestDoubles` and the in-memory/simulated implementations listed below.
- **`SeriesLibrary`** (`Core/Services/Series`) sits above the photo library and the store and keeps
  series, albums and metadata in step: saving a photo, creating, renaming and deleting series.
  Screens never talk to the photo library and the store separately.

| Protocol | Real implementation | Stand-in |
| --- | --- | --- |
| `CameraService` | `SystemCameraService` (+ `CaptureEngine`) | `SimulatedCameraService` (Simulator, UI tests), `CameraServiceStub` (unit tests) |
| `PhotoLibraryService` | `SystemPhotoLibraryService` (PhotoKit) | `InMemoryPhotoLibraryService` |
| `LocationService` | `SystemLocationService` (Core Location) | `FixedLocationService` |
| `SeriesStore` | `SwiftDataSeriesStore` | same, with an in-memory container |

## Composition root

`App/AppDependencies.swift` is the only place where concrete services are created
(`AppDependencies.live()`). `PentimoApp` creates it once and passes services into
view models. Previews and tests construct view models with doubles directly.

When a new service is added:

1. Define the protocol in `Core/Services/<Area>/<Area>Service.swift`.
2. Add the system implementation next to it (`System<Area>Service.swift`).
3. Add it to `AppDependencies`.
4. Add a test double in `PentimoTests/TestDoubles`.

## Main flows

**Taking a photo.** `CameraScreen` → `CameraViewModel.capture()` → `CameraService.capturePhoto` →
the photo is kept as `PendingPhoto` while the location is looked up in parallel →
`CaptureReviewSheet` → `CameraViewModel.savePendingPhoto(to:)` → `SeriesLibrary.save` →
photo library (asset + album) and SwiftData (`SeriesPhoto`).

**Reference overlay.** The reference (`ReferencePhoto`) comes from the photo picker, the last
Pentimo photo or the latest photo of a series. `OverlayPlacement` decides rotation and fit for the
way the iPhone is held; `ImageProcessing.edgeImage` creates the outline version off the main thread.

**Next photo of a series.** `SeriesDetailScreen` or *From Series…* in the reference menu →
`CameraViewModel.startNewPhoto(in:)`: the latest photo becomes the reference, the stored zoom is
restored exactly and the series becomes the active one.

**Recent photos.** `SeriesLibrary` remembers every photo taken with Pentimo as `RecentPhoto`
(asset identifier, date, zoom, place; up to 200, in `UserDefaults`). The thumbnail next to the
shutter opens `RecentPhotosScreen`; `SeriesLibrary.add(_:to:)` adds such a photo to a series later.

## Camera and orientation

`CaptureEngine` owns the `AVCaptureSession` and does all blocking work on its own serial queue.
`SystemCameraService` connects it to the preview layer and uses
`AVCaptureDevice.RotationCoordinator` so photos are saved upright.
The camera screen is locked to portrait (`OrientationLock`, `AppDelegate`); only the icons rotate,
driven by `DeviceOrientationObserver`. Series screens allow all orientations except upside down.
Zoom: the lens buttons come from `ZoomLevel.levels`; pinching and the zoom dial set any factor in
`ZoomLevel.displayRange` (from the widest lens up to about 10×) via `CameraViewModel.setZoomFactor`.
Lens buttons glide (`ramp(toVideoZoomFactor:)`), pinching sets the factor directly.
The Simulator has no camera, so `SimulatedCameraService` draws a sample scene whose "season"
changes with every photo.

## Data

- **Photos stay in the photo library.** SwiftData stores only metadata: the asset
  identifier, capture date and later location, weather and lens settings.
  This keeps the store small and iCloud sync fast.
- Models live in `Core/Models` and are written **CloudKit-compatible** from the start:
  every property has a default value or is optional, relationships are optional,
  no unique constraints. Sync is switched off (`cloudKitDatabase: .none` in
  `PersistenceController`) until there is a paid developer team with the iCloud capability.

## Folders

| Folder | Contains |
| --- | --- |
| `Pentimo/App` | App entry point, composition root |
| `Pentimo/Features/<Feature>` | Screens and view models of one feature (`…Screen.swift`, `…ViewModel.swift`, subviews) |
| `Pentimo/Core/Models` | SwiftData models |
| `Pentimo/Core/Services` | Service protocols and system implementations |
| `Pentimo/Resources` | Asset catalog, string catalogs, privacy manifest |
| `PentimoTests` | Swift Testing unit tests, mirroring the app's folder layout |
| `PentimoUITests` | XCTest UI tests for core flows |
| `Config` | Shared `.xcconfig` with bundle ID prefix and team ID |

The Xcode project uses **folder-synchronized groups**: any file placed in
`Pentimo/`, `PentimoTests/` or `PentimoUITests/` is part of the matching target
automatically. There is no need to add files in Xcode, and the project file rarely changes.

Features may later move into local Swift packages once they grow.

## Concurrency

The project uses Swift 6 with complete strict concurrency checking. The app and unit
test targets set the default actor isolation to `MainActor`, so UI code, view models
and services run on the main actor unless they opt out. Heavy work (image processing,
edge detection) will run in dedicated `nonisolated` or actor types.

## Localization

All user-facing text is written in English in code (`Text("…")`, `String(localized:)`)
and translated in `Resources/Localizable.xcstrings`. Permission texts and the display
name live in `Resources/InfoPlist.xcstrings`; the English fallbacks are the
`INFOPLIST_KEY_…` build settings of the app target.

## Privacy and App Store readiness

- Permission texts for camera, photo library (add and read/write) and location
  ("when in use") are in place.
- `Resources/PrivacyInfo.xcprivacy` declares no tracking and no collected data.
  It lists required-reason APIs; **update it whenever a new one is used**
  (currently `UserDefaults`, reason `CA92.1`, for the onboarding flag and the last photo).
- The location is read only when a photo is taken, never in the background.
- The app declares no non-exempt encryption (`ITSAppUsesNonExemptEncryption = NO`).

## Errors

Errors are modeled as dedicated types per service and shown to the user with a clear
message; they are never silently swallowed. The only deliberate crash is a failing
SwiftData container at launch, because the app cannot work without it.

## Testing

- **Unit tests** use Swift Testing (`@Test`, `#expect`) and cover view models and
  model logic with test doubles and in-memory SwiftData containers.
- **UI tests** use XCTest and cover the core flows (launch, onboarding, overlay, series).
  They launch the app with `-uiTesting`, which swaps in the in-memory photo library, the simulated
  camera, a fixed location and an in-memory database, and skips the onboarding (`-showOnboarding`
  shows it). UI tests run one after another, because parallel simulator clones are slow and flaky.
- What to try by hand after each feature is listed in [MANUAL_TESTING.md](MANUAL_TESTING.md).
- There is no CI yet; Xcode Cloud will follow. Run `swiftlint --strict` and the
  affected tests before every commit.
