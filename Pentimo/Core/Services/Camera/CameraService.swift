import CoreGraphics
import Foundation

/// Whether the app may use the camera.
enum CameraAuthorization: Equatable, Sendable {
    /// The user has not been asked yet.
    case notDetermined
    /// The user allowed camera access.
    case authorized
    /// The user denied access, or it is restricted (for example by Screen Time).
    case denied
}

/// The flash setting for the next photo.
enum FlashMode: String, CaseIterable, Sendable {
    case off
    case auto
    case on

    /// The mode that follows this one when the flash button is tapped (off → auto → on → off).
    var next: FlashMode {
        switch self {
        case .off: .auto
        case .auto: .on
        case .on: .off
        }
    }
}

/// A photo taken by the camera, not yet saved anywhere.
struct CapturedPhoto: Sendable {
    /// The encoded image (HEIC or JPEG) including metadata, ready to save to the photo library.
    let data: Data
    /// The zoom level the photo was taken with, as shown in the UI (for example 0.5, 1, 2).
    let zoomFactor: Double
}

/// Things that can go wrong with the camera, each with a message for the user.
enum CameraError: Error, Equatable {
    /// The user denied camera access.
    case notAuthorized
    /// No suitable camera was found, for example on a device without a back camera.
    case unavailable
    /// The camera could not be configured.
    case configurationFailed
    /// Taking the photo failed.
    case captureFailed

    var message: String {
        switch self {
        case .notAuthorized:
            String(localized: "Pentimo needs access to the camera. You can allow it in Settings.")
        case .unavailable:
            String(localized: "No camera is available on this device.")
        case .configurationFailed:
            String(localized: "The camera could not be started. Please try again.")
        case .captureFailed:
            String(localized: "The photo could not be taken. Please try again.")
        }
    }
}

/// Access to the device's back camera.
///
/// View models only know this protocol, never AVFoundation, so they can be tested
/// and previewed with a test double. ``SystemCameraService`` is the real implementation,
/// ``SimulatedCameraService`` stands in on the Simulator, which has no camera.
protocol CameraService: AnyObject {
    /// The current camera permission.
    var authorization: CameraAuthorization { get }

    /// The zoom levels the camera offers, for example 0.5×, 1×, 2× and 4×.
    /// Empty until the camera has been started.
    var zoomLevels: [ZoomLevel] { get }

    /// The zoom level currently in use; while pinching it can lie between the lens levels.
    var currentZoom: ZoomLevel { get }

    /// The displayed zoom factors reachable by pinching, for example 0.5…10.
    var zoomRange: ClosedRange<Double> { get }

    /// Whether the active camera has a flash.
    var hasFlash: Bool { get }

    /// Asks the user for camera access if not decided yet.
    /// - Returns: The permission after the request.
    func requestAuthorization() async -> CameraAuthorization

    /// Configures and starts the camera. Calling it again while running does nothing.
    func start() async throws(CameraError)

    /// Stops the camera, for example when the app goes to the background.
    func stop()

    /// Zooms to a level: one of ``zoomLevels``, or one in between while pinching.
    /// - Parameter animated: Glides to the new zoom, as when tapping a lens button.
    func setZoom(_ level: ZoomLevel, animated: Bool)

    /// Focuses and meters exposure on a point.
    /// - Parameter devicePoint: The point in the camera's coordinate space (0…1 in both axes).
    func focus(atDevicePoint devicePoint: CGPoint)

    /// Takes a photo.
    func capturePhoto(flash: FlashMode) async throws(CameraError) -> CapturedPhoto

    /// Connects the live image to a preview view.
    func connectPreview(_ view: CameraPreviewUIView)

    /// Sends the live image to a consumer, for example to compare it with the reference; `nil` stops it.
    func setFrameConsumer(_ consumer: (any LiveFrameConsumer)?)
}
