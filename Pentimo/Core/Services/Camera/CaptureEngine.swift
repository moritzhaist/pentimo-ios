@preconcurrency import AVFoundation
import CoreImage

/// The camera configuration that results from starting the engine.
///
/// `@unchecked Sendable` because `AVCaptureDevice` is not marked `Sendable`; the device is only
/// read (never reconfigured) outside the engine's queue.
nonisolated struct CaptureConfiguration: @unchecked Sendable {
    let device: AVCaptureDevice
    let zoomLevels: [ZoomLevel]
    let zoomRange: ClosedRange<Double>
    let initialZoom: ZoomLevel
    let hasFlash: Bool
}

/// Owns the `AVCaptureSession` and performs all blocking camera work off the main thread.
///
/// Thread safety: every access to the session, its inputs/outputs and the device configuration
/// happens on the private serial `queue`. The only exception is `session` itself, which the preview
/// layer needs on the main thread; `AVCaptureSession` supports that.
nonisolated final class CaptureEngine: @unchecked Sendable {
    /// The capture session, also used by the preview layer.
    let session = AVCaptureSession()

    private let photoOutput = AVCapturePhotoOutput()
    /// Delivers frames for the alignment guide; frames flow only while a consumer is set.
    private let videoOutput = AVCaptureVideoDataOutput()
    private let frameDelegate = FrameDelegate()
    private let videoQueue = DispatchQueue(label: "Pentimo.CaptureEngine.frames", qos: .utility)
    private let queue = DispatchQueue(label: "Pentimo.CaptureEngine")
    private var device: AVCaptureDevice?
    private var configuration: CaptureConfiguration?
    /// Delegates of photos still being processed; kept alive until they finish.
    private var pendingCaptures: [Int64: PhotoCaptureDelegate] = [:]
    /// Whether the session should be running: set by `start()`, cleared by `stop()`.
    private var wantsRunning = false
    private var runtimeErrorObserver: (any NSObjectProtocol)?

    init() {
        // When iOS resets its media services (rare, but possible after heavy load), the session stops
        // with a runtime error and the preview would stay black. Restart it, as Apple's AVCam does.
        runtimeErrorObserver = NotificationCenter.default.addObserver(
            forName: AVCaptureSession.runtimeErrorNotification,
            object: session,
            queue: nil
        ) { [weak self] notification in
            let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError
            guard error?.code == .mediaServicesWereReset else { return }
            self?.restartAfterReset()
        }
    }

    deinit {
        if let runtimeErrorObserver {
            NotificationCenter.default.removeObserver(runtimeErrorObserver)
        }
    }

    /// Configures the session on first use and starts it.
    func start() async throws(CameraError) -> CaptureConfiguration {
        let result: Result<CaptureConfiguration, CameraError> = await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.startOnQueue())
            }
        }
        return try result.get()
    }

    /// Stops the session.
    func stop() {
        queue.async {
            self.wantsRunning = false
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    /// Sends frames to a consumer, or stops sending them.
    func setFrameConsumer(_ consumer: (any LiveFrameConsumer)?) {
        queue.async {
            self.frameDelegate.consumer = consumer
            self.videoOutput.setSampleBufferDelegate(consumer == nil ? nil : self.frameDelegate, queue: self.videoQueue)
        }
    }

    /// Sets the zoom factor of the device.
    /// - Parameter animated: Glides to the factor instead of jumping, as the system Camera app does for lens buttons.
    func setZoom(_ factor: CGFloat, animated: Bool) {
        queue.async {
            guard let device = self.device else { return }
            self.withLockedDevice(device) {
                let factor = min(max(factor, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
                if animated {
                    device.ramp(toVideoZoomFactor: factor, withRate: Self.zoomRampRate)
                } else {
                    if device.isRampingVideoZoom {
                        device.cancelVideoZoomRamp()
                    }
                    device.videoZoomFactor = factor
                }
            }
        }
    }

    /// Focuses and meters exposure on a point in device coordinates, then keeps adjusting automatically.
    func focus(at devicePoint: CGPoint) {
        queue.async {
            guard let device = self.device else { return }
            self.withLockedDevice(device) {
                if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
                    device.focusPointOfInterest = devicePoint
                    device.focusMode = .autoFocus
                }
                if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.autoExpose) {
                    device.exposurePointOfInterest = devicePoint
                    device.exposureMode = .autoExpose
                }
                device.isSubjectAreaChangeMonitoringEnabled = true
            }
        }
    }

    /// Takes a photo and returns its encoded data.
    /// - Parameter rotationAngle: The rotation that makes the photo upright, from the rotation coordinator.
    func capture(flash: FlashMode, rotationAngle: CGFloat) async throws(CameraError) -> Data {
        let result: Result<Data, CameraError> = await withCheckedContinuation { continuation in
            queue.async {
                self.captureOnQueue(flash: flash, rotationAngle: rotationAngle) { result in
                    continuation.resume(returning: result)
                }
            }
        }
        return try result.get()
    }

    // MARK: - Queue-only helpers

    private func restartAfterReset() {
        queue.async {
            guard self.wantsRunning, self.configuration != nil, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    private func startOnQueue() -> Result<CaptureConfiguration, CameraError> {
        wantsRunning = true
        if configuration == nil {
            switch configureOnQueue() {
            case .success(let configuration):
                self.configuration = configuration
            case .failure(let error):
                return .failure(error)
            }
        }
        if !session.isRunning {
            session.startRunning()
        }
        guard let configuration else { return .failure(.configurationFailed) }
        return .success(configuration)
    }

    private func configureOnQueue() -> Result<CaptureConfiguration, CameraError> {
        guard let device = Self.bestBackCamera() else { return .failure(.unavailable) }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo

        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            return .failure(.configurationFailed)
        }
        session.addInput(input)
        guard session.canAddOutput(photoOutput) else { return .failure(.configurationFailed) }
        session.addOutput(photoOutput)
        // Frames for the alignment guide are optional: without them the camera works as before.
        videoOutput.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
        }
        if let largest = device.activeFormat.supportedMaxPhotoDimensions.last {
            photoOutput.maxPhotoDimensions = largest
        }
        photoOutput.maxPhotoQualityPrioritization = .quality

        let levels = ZoomLevel.levels(
            switchOverFactors: device.virtualDeviceSwitchOverVideoZoomFactors.map(\.doubleValue),
            displayMultiplier: Double(device.displayVideoZoomFactorMultiplier),
            maxDeviceFactor: Double(device.maxAvailableVideoZoomFactor)
        )
        let zoomRange = ZoomLevel.displayRange(
            levels: levels,
            maxDeviceFactor: Double(device.maxAvailableVideoZoomFactor),
            displayMultiplier: Double(device.displayVideoZoomFactorMultiplier)
        )
        let initialZoom = ZoomLevel.closest(to: 1, in: levels) ?? .standard
        withLockedDevice(device) {
            device.videoZoomFactor = initialZoom.deviceFactor
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
        }
        self.device = device
        return .success(CaptureConfiguration(
            device: device,
            zoomLevels: levels,
            zoomRange: zoomRange,
            initialZoom: initialZoom,
            hasFlash: device.hasFlash
        ))
    }

    private func captureOnQueue(
        flash: FlashMode,
        rotationAngle: CGFloat,
        completion: @escaping @Sendable (Result<Data, CameraError>) -> Void
    ) {
        guard session.isRunning else {
            completion(.failure(.captureFailed))
            return
        }
        let settings = photoOutput.availablePhotoCodecTypes.contains(.hevc)
            ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            : AVCapturePhotoSettings()
        settings.maxPhotoDimensions = photoOutput.maxPhotoDimensions
        settings.photoQualityPrioritization = .balanced
        let flashMode = Self.avFlashMode(for: flash)
        if photoOutput.supportedFlashModes.contains(flashMode) {
            settings.flashMode = flashMode
        }
        if let connection = photoOutput.connection(with: .video), connection.isVideoRotationAngleSupported(rotationAngle) {
            connection.videoRotationAngle = rotationAngle
        }

        let id = settings.uniqueID
        let delegate = PhotoCaptureDelegate { [weak self] result in
            completion(result)
            guard let self else { return }
            self.queue.async { self.pendingCaptures[id] = nil }
        }
        pendingCaptures[id] = delegate
        photoOutput.capturePhoto(with: settings, delegate: delegate)
    }

    private func withLockedDevice(_ device: AVCaptureDevice, _ change: () -> Void) {
        do {
            try device.lockForConfiguration()
            change()
            device.unlockForConfiguration()
        } catch {
            // Another process holds the lock; the change is skipped and the camera keeps working.
        }
    }

    /// How fast lens buttons zoom, in powers of two per second.
    private static let zoomRampRate: Float = 6

    /// Prefers the multi-lens camera so that 0.5× and telephoto are available.
    private static func bestBackCamera() -> AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera],
            mediaType: .video,
            position: .back
        ).devices.first
    }

    private static func avFlashMode(for mode: FlashMode) -> AVCaptureDevice.FlashMode {
        switch mode {
        case .off: .off
        case .auto: .auto
        case .on: .on
        }
    }
}

/// Receives the callbacks for one photo capture and reports the encoded data once.
nonisolated private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: @Sendable (Result<Data, CameraError>) -> Void
    private var data: Data?

    init(completion: @escaping @Sendable (Result<Data, CameraError>) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        data = error == nil ? photo.fileDataRepresentation() : nil
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        if let data, error == nil {
            completion(.success(data))
        } else {
            completion(.failure(.captureFailed))
        }
    }
}

/// Hands camera frames to the consumer, turned upright for the portrait screen.
nonisolated private final class FrameDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var storedConsumer: (any LiveFrameConsumer)?

    var consumer: (any LiveFrameConsumer)? {
        get { lock.withLock { storedConsumer } }
        set { lock.withLock { storedConsumer = newValue } }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let consumer, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        // The back camera delivers landscape frames; turning them clockwise matches the portrait preview.
        consumer.consume(CIImage(cvPixelBuffer: pixelBuffer).oriented(.right))
    }
}
