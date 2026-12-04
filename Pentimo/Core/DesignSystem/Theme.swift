import SwiftUI

/// Shared layout values, so all screens use the same spacing and sizes.
enum Theme {
    /// Standard spacing between related elements.
    static let spacing: CGFloat = 12
    /// Diameter of the shutter button, matching the system Camera app.
    static let shutterSize: CGFloat = 76
    /// Size of round tool buttons on the camera screen.
    static let toolButtonSize: CGFloat = 44
    /// Size of the last-photo thumbnail next to the shutter.
    static let thumbnailSize: CGFloat = 52
    /// Aspect ratio (width / height) of the camera image in portrait: 3:4.
    static let cameraAspectRatio: CGFloat = 3.0 / 4.0
}
