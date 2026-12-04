import Foundation

/// State and actions of the camera screen.
///
/// For now this is a placeholder that only reports the camera permission.
/// Preview, capture and the reference overlay follow in the camera feature.
@Observable
final class CameraViewModel {
    private let cameraService: any CameraService

    /// The camera permission as last read from the service.
    private(set) var authorization: CameraAuthorization

    init(cameraService: any CameraService) {
        self.cameraService = cameraService
        self.authorization = cameraService.authorization
    }

    /// A short, localized description of the camera permission.
    var statusText: String {
        switch authorization {
        case .notDetermined:
            String(localized: "Camera access has not been requested yet.")
        case .authorized:
            String(localized: "Camera access granted.")
        case .denied:
            String(localized: "Camera access denied. You can allow it in Settings.")
        }
    }

    /// Re-reads the permission, for example when the app returns to the foreground.
    func refresh() {
        authorization = cameraService.authorization
    }
}
