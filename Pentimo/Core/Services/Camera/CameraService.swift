/// Whether the app may use the camera.
enum CameraAuthorization: Equatable, Sendable {
    /// The user has not been asked yet.
    case notDetermined
    /// The user allowed camera access.
    case authorized
    /// The user denied access, or it is restricted (for example by Screen Time).
    case denied
}

/// Access to the device camera.
///
/// View models only know this protocol, never AVFoundation, so they can be tested
/// and previewed with a test double. Capture, zoom and flash will be added together
/// with the camera feature.
protocol CameraService: AnyObject {
    /// The current camera permission.
    var authorization: CameraAuthorization { get }

    /// Asks the user for camera access if not decided yet.
    /// - Returns: The permission after the request.
    func requestAuthorization() async -> CameraAuthorization
}
