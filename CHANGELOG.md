# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- App icon: a tree on a hill with its shifted outline (light, dark and tinted variants).
- Camera: live preview, shutter, zoom levels (0.5×, 1×, 2×, telephoto depending on the iPhone),
  flash (off/auto/on) and tap to focus. Photos are saved to the photo library.
- Camera screen stays in portrait like the system Camera app; icons rotate with the iPhone,
  photos taken in landscape are saved upright.
- Reference overlay: choose an earlier photo from the library or use the last Pentimo photo;
  it lies over the camera image with adjustable opacity and can be hidden briefly.
- Outline mode: shows only the edges of the reference (Core Image), for scenes that changed a lot.
- Landscape references rotate to match when the iPhone is held sideways; a hint appears when the
  orientation or aspect ratio does not match.
- Review after each photo: *Save Only*, *Add to Series* (existing or new) or discard.
  Every photo is saved to the photo library; each series gets its own album.
- Series overview with cover photo, number of photos and date; rename and delete
  (photos stay in the library unless deleting them is chosen).
- Series detail: chronological grid, photo viewer, remove a photo from a series,
  and a before/after comparison with a draggable divider.
- *New Photo* from a series: its latest photo becomes the reference and the zoom of the
  last photo is restored; the active series is shown at the top of the camera.
- Location: where a photo was taken is stored with it (and in the photo library), only while the app
  is in use and only when a photo is taken. Can be switched off per series. The series detail shows
  a map of all places with a button to open Apple Maps.
- Onboarding on first launch (three pages: the idea, permissions with reasons, start); can be skipped.
- Rule-of-thirds grid, switched on and off at the top of the camera; the setting is kept.
- Pinch to zoom, and a zoom dial when holding a lens button; series restore the exact zoom.
- The thumbnail next to the shutter opens the photos taken with Pentimo (newest first, swipe for
  older ones); a photo can be added to a series afterwards or used as reference.
- Photo viewer: swipe between the photos of a series (and between recent photos); an info button
  shows date, lens, zoom, resolution, file size, exposure values and place.
- *Series* button at the top of the camera for the series overview; the reference menu offers
  *From Series…*.
- Level: every photo stores how the iPhone was held (tilt up/down, horizon tilt, compass direction).
  With such a photo as reference, a level in the middle of the image shows the difference and turns
  green with a light tap when it matches; with the grid on and no such reference, it helps to hold
  the iPhone straight (level horizon, camera at the horizon, with an arrow for tilting forwards or backwards).
- Alignment guide: the camera image is compared with the reference a few times per second (by their
  outlines, so changed colours and seasons matter little). A capsule at the top says what to do
  ("Further left", "Closer" …) with a match in percent, and turns green with a tap when lined up.
  Can be switched off in the overlay style menu.
- Photos deleted in the Photos app are removed from all series and from the recent photos (on launch,
  when the app becomes active, when a series opens and while the library changes), with a short notice
  once. A series that becomes empty stays. Only with full photo access; with limited access nothing is removed.

### Changed

- The opacity slider, outline and hide buttons sit upright at the right edge of the camera image.
- The outline button became the overlay style menu (photo, outlines, alignment guide).
- A photo can belong to several series: the series list marks the ones it is in, the photo info lists
  them, and deleting a series with its photos keeps photos that are also in another series.
- The thumbnail next to the shutter and *Use Last Photo* use the newest Pentimo photo that still
  exists, instead of showing an empty thumbnail or "The photo is no longer in your photo library".
- The outer ring of the shutter is petrol, the app's accent colour.
- Simulated camera with a drawn sample scene for the Simulator and UI tests.
- Xcode project for the iPhone app (iOS 27, portrait and landscape) with unit and UI test targets.
- Feature-based folder structure with an MVVM placeholder camera screen.
- Service protocols for camera and photo library with system implementations.
- SwiftData models for series and photo metadata, prepared for CloudKit sync.
- English and German string catalogs, including permission texts.
- Privacy manifest (`PrivacyInfo.xcprivacy`) and petrol accent colour.
- SwiftLint configuration, README, architecture documentation and decision records.
- Manual test guide (`docs/MANUAL_TESTING.md`) and a record of the v1 product defaults.

### Fixed

- A photo is saved only once when a series is tapped twice quickly; the same for adding a recent photo to a new series.
- Declining iOS's "Delete photos?" confirmation no longer shows a misleading "not enough space" error.
- The photo viewer shows "Photo Not Available" for photos deleted in the Photos app instead of loading forever,
  and loads photos at a smaller size to keep memory use low while swiping.
- The camera restarts by itself after iOS resets its media services, instead of staying black.
- Two simultaneous location permission requests no longer leave one of them waiting forever.
