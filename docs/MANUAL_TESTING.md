# Manual testing

What to try after each feature, in the Simulator (⌘R in Xcode) or on an iPhone.
The Simulator has no camera; Pentimo shows a drawn sample scene there instead.
Each photo taken changes the scene's "season", so overlays show visible differences.

## Onboarding

- On first launch three pages appear. *Continue* walks through them, *Skip* goes straight to the camera.
- Page 2 lets you allow camera and photo access; the rows show a check mark once allowed.
- To see the onboarding again, delete the app and install it again.

## Camera

- The app opens directly in the camera. Allow camera access when asked.
- Tap 0.5 / 1 / 2 (and the telephoto level on Pro iPhones) to change the zoom.
- Tap the flash button: off → automatic → on.
- Tap the image: a yellow focus square appears (real focus only on an iPhone).
- Take a photo: on first use, allow access to photos. The photo appears in the Photos app
  and as a thumbnail bottom left.
- Turn the iPhone sideways: the layout stays, icons turn. A landscape photo is saved upright.
- Deny camera access in Settings › Pentimo: the camera screen explains it and offers to open Settings.

## Reference overlay

- Take a photo, then tap the layers button right of the shutter › *Use Last Photo*.
  The photo lies over the camera image; in the Simulator the scene has changed, so both are visible.
- Drag the slider to change the opacity. Tap the eye (top right) to hide the reference briefly.
- Tap the outline button (top right): only the outlines of the reference remain.
- *Choose from Library* picks any photo. Try a landscape photo: while you hold the iPhone upright
  a hint asks you to turn it; held sideways, the photo lines up with the camera image.
- *Remove Reference* in the same menu removes it.

## Series

- Take a photo. In the sheet, choose *Add to Series*, type a name (for example "Garden") and tap *Create*.
  The series name appears at the top of the camera.
- Take another photo: the sheet now offers *Add to “Garden”* directly.
- Tap the thumbnail bottom left: the series overview opens. Open "Garden" to see the grid.
- Tap a photo to view it large. Long-press a photo › *Remove from Series*.
- ••• › *Compare*: drag the divider between before and after; pick other photos below.
- Tap the camera button at the bottom: back in the camera, the last photo of the series is the
  reference and the zoom of that photo is set again.
- In the Photos app, the album "Garden" contains the series photos.
- Swipe left on a series › *Delete*: choose to keep or delete the photos.

## Location

- On the first photo, iOS asks for location access ("While Using the App").
  In the Simulator choose a location under Features › Location (for example *Apple*).
- Add a few photos to a series: the series detail shows a map with a marker per photo.
  The map button opens Apple Maps at the latest place.
- ••• › *Save Location* switches locations off for this series; new photos then have no place.
- Weather data is not part of this version: WeatherKit requires a paid Apple Developer account.
