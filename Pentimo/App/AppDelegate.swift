import UIKit

/// Handles the few things SwiftUI cannot do on its own, currently the orientation lock.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        OrientationLock.mask
    }
}

/// Controls which interface orientations are allowed.
///
/// The camera screen stays in portrait and only rotates its icons, like the system Camera app.
/// Series and settings screens rotate normally.
enum OrientationLock {
    /// The orientations currently allowed.
    private(set) static var mask: UIInterfaceOrientationMask = .portrait

    /// Allows only portrait (camera) or all orientations except upside down (other screens).
    static func set(_ newMask: UIInterfaceOrientationMask) {
        guard newMask != mask else { return }
        mask = newMask
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            windowScene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: newMask)) { _ in
                // The system refuses an update only if the orientation is already locked by the user; nothing to do.
            }
        }
    }
}
