import AVFoundation

/// ``CameraService`` backed by AVFoundation.
///
/// The blocking session work happens in ``CaptureEngine``; this class connects it to the
/// preview and keeps track of the rotation, so photos are upright in portrait and landscape.
final class SystemCameraService: CameraService {
    private let engine = CaptureEngine()
    private var device: AVCaptureDevice?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private weak var previewView: CameraPreviewUIView?

    private(set) var zoomLevels: [ZoomLevel] = []
    private(set) var currentZoom: ZoomLevel = .standard
    private(set) var zoomRange: ClosedRange<Double> = 1...1
    private(set) var hasFlash = false

    var authorization: CameraAuthorization {
        Self.map(AVCaptureDevice.authorizationStatus(for: .video))
    }

    func requestAuthorization() async -> CameraAuthorization {
        guard authorization == .notDetermined else { return authorization }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        return granted ? .authorized : .denied
    }

    func start() async throws(CameraError) {
        guard authorization == .authorized else { throw .notAuthorized }
        let configuration = try await engine.start()
        device = configuration.device
        zoomLevels = configuration.zoomLevels
        zoomRange = configuration.zoomRange
        currentZoom = configuration.initialZoom
        hasFlash = configuration.hasFlash
        updateRotationCoordinator()
    }

    func stop() {
        engine.stop()
    }

    func setZoom(_ level: ZoomLevel, animated: Bool) {
        currentZoom = level
        engine.setZoom(level.deviceFactor, animated: animated)
    }

    func focus(atDevicePoint devicePoint: CGPoint) {
        engine.focus(at: devicePoint)
    }

    func capturePhoto(flash: FlashMode) async throws(CameraError) -> CapturedPhoto {
        let angle = rotationCoordinator?.videoRotationAngleForHorizonLevelCapture ?? 90
        let data = try await engine.capture(flash: flash, rotationAngle: angle)
        return CapturedPhoto(data: data, zoomFactor: currentZoom.displayFactor)
    }

    func setFrameConsumer(_ consumer: (any LiveFrameConsumer)?) {
        engine.setFrameConsumer(consumer)
    }

    func connectPreview(_ view: CameraPreviewUIView) {
        previewView = view
        view.previewLayer.session = engine.session
        updateRotationCoordinator()
    }

    /// Creates the rotation coordinator once both the device and the preview are known.
    private func updateRotationCoordinator() {
        guard let device, let previewView else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewView.previewLayer)
        rotationCoordinator = coordinator
        // The camera screen is locked to portrait, so the preview angle does not change afterwards.
        if let connection = previewView.previewLayer.connection {
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            if connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
        }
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
