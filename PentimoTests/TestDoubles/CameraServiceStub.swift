import CoreGraphics
import Foundation
@testable import Pentimo

/// A ``CameraService`` whose behaviour the test controls.
final class CameraServiceStub: CameraService {
    var authorization: CameraAuthorization
    /// What `requestAuthorization()` should switch to.
    var authorizationAfterRequest: CameraAuthorization
    var zoomLevels: [ZoomLevel] = [
        ZoomLevel(displayFactor: 0.5, deviceFactor: 1),
        ZoomLevel(displayFactor: 1, deviceFactor: 2),
        ZoomLevel(displayFactor: 2, deviceFactor: 4),
    ]
    var zoomRange: ClosedRange<Double> = 0.5...10
    var currentZoom = ZoomLevel(displayFactor: 1, deviceFactor: 2)
    var hasFlash = true
    /// The error `start()` throws, if any.
    var startError: CameraError?
    /// The error `capturePhoto(flash:)` throws, if any.
    var captureError: CameraError?
    /// The data returned by `capturePhoto(flash:)`.
    var photoData = Data([0x01, 0x02])

    private(set) var isRunning = false
    private(set) var lastFlashMode: FlashMode?
    private(set) var focusedPoint: CGPoint?

    init(authorization: CameraAuthorization, authorizationAfterRequest: CameraAuthorization = .authorized) {
        self.authorization = authorization
        self.authorizationAfterRequest = authorizationAfterRequest
    }

    func requestAuthorization() async -> CameraAuthorization {
        authorization = authorizationAfterRequest
        return authorization
    }

    func start() async throws(CameraError) {
        if let startError { throw startError }
        isRunning = true
    }

    func stop() {
        isRunning = false
    }

    func setZoom(_ level: ZoomLevel, animated: Bool) {
        currentZoom = level
    }

    func focus(atDevicePoint devicePoint: CGPoint) {
        focusedPoint = devicePoint
    }

    func capturePhoto(flash: FlashMode) async throws(CameraError) -> CapturedPhoto {
        lastFlashMode = flash
        if let captureError { throw captureError }
        return CapturedPhoto(data: photoData, zoomFactor: currentZoom.displayFactor)
    }

    func connectPreview(_ view: CameraPreviewUIView) {}

    private(set) var frameConsumer: (any LiveFrameConsumer)?

    func setFrameConsumer(_ consumer: (any LiveFrameConsumer)?) {
        frameConsumer = consumer
    }
}
