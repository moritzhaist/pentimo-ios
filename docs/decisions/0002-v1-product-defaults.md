# 2. Defaults for open product questions in v1

Date: 2026-12-05
Status: accepted (confirmed by Moritz on 2026-12-05, except where noted)

## Context

The concept leaves several questions open. To build v1 without waiting, each got a simple default
that can be changed later without large rework.

## Decision

| Question | Default in v1 |
| --- | --- |
| Aspect ratio | 4:3 only, like the system Camera app. Other references are shown in full with a hint. Confirmed; a format per series (chosen when the series starts) may come later. |
| Reference movable/scalable? | No. The reference stays fixed; the user moves the iPhone. The level and the alignment guide help with that. (Default kept; no answer from Moritz.) |
| Photo deleted in the Photos app | It is removed from every series and from the recent photos automatically (with its stored attitude), with a short one-time notice. An emptied series stays. Covers and references fall back to the newest remaining photo. The "no longer in library" placeholder only remains as fallback (for example limited photo access). |
| One photo in several series? | Yes (changed by Moritz). The series list marks the series a photo is in; deleting a series with its photos keeps photos that are also in another series. |
| Name in the UI | "Serie" / "Series". Confirmed. |
| iPad | iPhone app only (runs in compatibility mode on iPad). |
| Weather | Not in this version: WeatherKit needs a paid Apple Developer Program membership. |
| iCloud sync | Prepared (CloudKit-compatible models), switched on once a paid team exists. |
| After a photo | A review sheet: add to the active series, choose/create a series, save only, or discard. |
| Tip jar, review prompt, widget | Not in v1 (see version plan). |
| Bundle ID | `com.moritzhaist.pentimo`. Confirmed; it cannot be changed once the app is in the App Store. |
| Overlay styles | Photo and outlines. Wipe, blink and difference were tried as experiments and removed again. |

## Consequences

All defaults are local decisions in one place each (`OverlayPlacement`, `SeriesLibrary`,
`CaptureReviewSheet`, `PersistenceController`, `Config/Shared.xcconfig`), so changing one does not affect the others.
