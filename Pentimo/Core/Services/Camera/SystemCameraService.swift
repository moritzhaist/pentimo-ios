import AVFoundation

/// ``CameraService`` backed by AVFoundation.
final class SystemCameraService: CameraService {
    var authorization: CameraAuthorization {
        Self.map(AVCaptureDevice.authorizationStatus(for: .video))
    }

    func requestAuthorization() async -> CameraAuthorization {
        guard authorization == .notDetermined else { return authorization }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        return granted ? .authorized : .denied
    }

    private static func map(_ status: AVAuthorizationStatus) -> CameraAuthorization {
        switch status {
        case .authorized:
            .authorized
        case .notDetermined:
            .notDetermined
        case .denied, .restricted:
            .denied
        @unknown default:
            .denied
        }
    }
}
