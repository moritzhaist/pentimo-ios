# 2. Defaults for open product questions in v1

Date: 2026-12-05
Status: proposed (to be confirmed by Moritz)

## Context

The concept leaves several questions open. To build v1 without waiting, each got a simple default
that can be changed later without large rework.

## Decision

| Question | Default in v1 |
| --- | --- |
| Aspect ratio | 4:3 only, like the system Camera app. Other references are shown in full with a hint. |
| Reference movable/scalable? | No. The reference stays fixed; the user moves the iPhone. |
| Photo deleted in the Photos app | The series keeps a gap with a "no longer in library" placeholder; nothing is removed silently. |
| One photo in several series? | No. A photo belongs to at most one series. |
| Name in the UI | "Serie" / "Series". |
| iPad | iPhone app only (runs in compatibility mode on iPad). |
| Weather | Not in this version: WeatherKit needs a paid Apple Developer Program membership. |
| iCloud sync | Prepared (CloudKit-compatible models), switched on once a paid team exists. |
| After a photo | A review sheet: add to the active series, choose/create a series, save only, or discard. |
| Tip jar, review prompt, widget | Not in v1 (see version plan). |

## Consequences

All defaults are local decisions in one place each (`OverlayPlacement`, `SeriesLibrary`,
`CaptureReviewSheet`, `PersistenceController`), so changing one does not affect the others.
