import SwiftUI
import UIKit

/// How the user holds the iPhone, reduced to the three orientations the camera supports.
enum HoldingOrientation: Equatable, Sendable {
    case portrait
    /// Rotated counter-clockwise, the top of the iPhone points left.
    case landscapeLeft
    /// Rotated clockwise, the top of the iPhone points right.
    case landscapeRight

    /// The rotation that keeps an icon or image upright on the portrait-locked camera screen.
    var uprightRotation: Angle {
        switch self {
        case .portrait: .zero
        case .landscapeLeft: .degrees(90)
        case .landscapeRight: .degrees(-90)
        }
    }

    var isLandscape: Bool {
        self != .portrait
    }

    /// Maps the device orientation; face up, face down and upside down return `nil`
    /// so the last meaningful orientation is kept.
    init?(_ orientation: UIDeviceOrientation) {
        switch orientation {
        case .portrait: self = .portrait
        case .landscapeLeft: self = .landscapeLeft
        case .landscapeRight: self = .landscapeRight
        default: return nil
        }
    }
}

/// Publishes how the iPhone is held, even while the interface is locked to portrait.
@Observable
final class DeviceOrientationObserver {
    private(set) var orientation: HoldingOrientation = .portrait
    private var observer: (any NSObjectProtocol)?

    /// Starts listening for orientation changes.
    func start() {
        guard observer == nil else { return }
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        update()
        observer = NotificationCenter.default.addObserver(
            forName: UIDevice.orientationDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    /// Stops listening.
    func stop() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            UIDevice.current.endGeneratingDeviceOrientationNotifications()
        }
        observer = nil
    }

    private func update() {
        if let orientation = HoldingOrientation(UIDevice.current.orientation) {
            self.orientation = orientation
        }
    }
}
