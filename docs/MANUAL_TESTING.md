# Manual testing

What to try after each feature, in the Simulator (⌘R in Xcode) or on an iPhone.
The Simulator has no camera; Pentimo shows a drawn sample scene there instead.
Each photo taken changes the scene's "season", so overlays show visible differences.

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
