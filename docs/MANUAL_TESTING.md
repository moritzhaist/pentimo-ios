# Manual testing

What to try after each feature, in the Simulator (⌘R in Xcode) or on an iPhone.
The Simulator has no camera; Pentimo shows a drawn sample scene there instead.
Each photo taken changes the scene's "season", so overlays show visible differences.

## App icon

- The home screen shows the tree-on-a-hill icon in petrol.
- Settings > Home Screen & App Library > Appearance (or long-press the home screen > Edit > Customize): *Dark* shows the dark icon, *Tinted* the tinted one.
- If the old blank icon still shows, delete the app and install it again.

## Onboarding

- On first launch three pages appear. *Continue* walks through them, *Skip* goes straight to the camera.
- Page 2 lets you allow camera and photo access; the rows show a check mark once allowed.
- To see the onboarding again, delete the app and install it again.

## Camera

- The app opens directly in the camera. Allow camera access when asked.
- Tap 0.5 / 1 / 2 (and the telephoto level on Pro iPhones) to change the zoom.
- Pinch the image to zoom freely; a zoom dial appears below the image and the lens button shows
  the exact value (for example 1.4×).
- Touch and hold a lens button, then slide sideways: the dial follows your finger.
- Tap the grid button (top left, next to the flash): thirds lines appear. Close and reopen the app:
  the grid is still on.
- The outer ring of the shutter is petrol.
- Tap the flash button: off → automatic → on.
- Tap the image: a yellow focus square appears (real focus only on an iPhone).
- Take a photo: on first use, allow access to photos. The photo appears in the Photos app
  and as a thumbnail bottom left.
- Tap the thumbnail: the photo opens large. Swipe right for older photos. *Add to Series* adds it
  to a series afterwards (the button then shows the series), *Use as Reference* goes back to the
  camera with this photo over the image.
- Turn the iPhone sideways: the layout stays, icons turn. A landscape photo is saved upright.
- Deny camera access in Settings › Pentimo: the camera screen explains it and offers to open Settings.

## Reference overlay

- Take a photo, then tap the layers button right of the shutter › *Use Last Photo*.
  The photo lies over the camera image; in the Simulator the scene has changed, so both are visible.
- The reference tools sit at the right edge of the image. Drag the upright slider to change the
  opacity (up = more visible). Tap the eye to hide the reference briefly.
- Tap the style button below the eye › *Outlines*: only the outlines of the reference remain.
- *From Series…* in the same menu continues a series: its latest photo becomes the reference.
- *Choose from Library* picks any photo. Try a landscape photo: while you hold the iPhone upright
  a hint asks you to turn it; held sideways, the photo lines up with the camera image.
- *Remove Reference* in the same menu removes it.

## Alignment help (level and guide)

Best tried on the iPhone: the Simulator has no motion sensors and a fixed sample scene.

- Switch the grid on: a level appears in the middle. Tilt the iPhone sideways: the middle line turns
  like the horizon. Tilt it forwards or backwards: the line moves up or down and an arrow with
  degrees at the right says which way to tilt. Held straight (camera at the horizon), the line
  closes and turns green, and the iPhone taps lightly. Also try it held sideways.
- Take a photo of a scene, then use it as reference (*Use Last Photo*). The level now compares with
  that photo, even with the grid off: point higher or lower and the line moves up or down; turn
  left or right and a small arrow with degrees appears below it. Back in the same position, it turns green.
- With the reference on, a capsule at the top says what to do: *Further left/right*, *Higher*,
  *Lower*, *Closer*, *Farther away*, and how well it matches in percent. Follow it: at *Lined up* it
  turns green and the iPhone taps. Point at something else: *Looking for the scene*.
- Style button › *Alignment Guide* switches the capsule off and on (kept after restarting).
- Photos taken before this version have no stored attitude: with them, the level only shows the horizon
  when the grid is on.

## Series

- Take a photo. In the sheet, choose *Add to Series*, type a name (for example "Garden") and tap *Create*.
  The series name appears at the top of the camera.
- Take another photo: the sheet now offers *Add to “Garden”* directly.
- Tap *Series* at the top right: the series overview opens. Open "Garden" to see the grid.
- Tap a photo to view it large; swipe sideways for the other photos of the series ("2 of 5").
  The info button (top left) shows date, lens, zoom, resolution, file size, exposure and place;
  it stays on while you swipe. Long-press a photo in the grid › *Remove from Series*.
- ••• › *Compare*: drag the divider between before and after; pick other photos below.
- Tap the camera button at the bottom: back in the camera, the last photo of the series is the
  reference and the zoom of that photo is set again.
- In the Photos app, the album "Garden" contains the series photos.
- Swipe left on a series › *Delete*: choose to keep or delete the photos.
- A photo can be in several series: tap the thumbnail next to the shutter, open a photo that is
  already in a series and tap *In “…”*. The list marks that series with a check mark; choose
  another one. The button then says *In 2 Series*, and the info button lists both.
- Delete one of the two series together with its photos: the shared photo stays in the photo
  library and in the other series.
- Photos deleted in the Photos app (needs full photo access): put three photos into a series, delete
  one of them in the Photos app (also the newest one) and switch back to Pentimo. A capsule at the
  bottom says "1 photo deleted in the Photos app was removed from your series." and disappears after
  a few seconds. The series shows no empty tile, its cover and the reference for *New Photo* are the
  newest remaining photo. Delete all photos of a series: the series stays, empty.
- The thumbnail next to the shutter then shows the newest Pentimo photo that still exists (or none).
  Reference › *Use Last Photo* takes that photo; with no Pentimo photo left the menu no longer offers it.
- With limited photo access (only selected photos) nothing is removed.

## Location

- On the first photo, iOS asks for location access ("While Using the App").
  In the Simulator choose a location under Features › Location (for example *Apple*).
- Add a few photos to a series: the series detail shows a map with a marker per photo.
  The map button opens Apple Maps at the latest place.
- ••• › *Save Location* switches locations off for this series; new photos then have no place.
- Weather data is not part of this version: WeatherKit requires a paid Apple Developer account.

## Stability checks (pre-merge review)

- After taking a photo, tap a series in *Add to Series* twice quickly: the photo appears only once
  in the series and once in the photo library.
- Swipe left on a series › *Delete* › delete the photos too, then tap *Don't Allow* in the iOS
  dialog: no error appears and the series stays.
- Delete a series photo in the Photos app, then open the series and tap that photo: the viewer
  shows "Photo Not Available" instead of a spinner.
- Swipe quickly through 20+ photos in a series: the app stays smooth and does not quit.
