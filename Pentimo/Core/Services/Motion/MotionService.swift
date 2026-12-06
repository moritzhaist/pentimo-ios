import Foundation

/// The live attitude of the iPhone (tilt and compass direction), for the level on the camera screen
/// and to store with every photo.
///
/// Implementations are `@Observable`, so views that read ``attitude`` update as the iPhone moves.
protocol MotionService: AnyObject {
    /// The current attitude; `nil` before the first reading or without motion sensors.
    var attitude: CaptureAttitude? { get }

    /// Starts reading the sensors. Calling it again while running does nothing.
    func start()

    /// Stops reading the sensors, to save power while the camera is not visible.
    func stop()
}

/// A ``MotionService`` that always reports the same attitude; for the Simulator, previews and tests.
@Observable
final class FixedMotionService: MotionService {
    var attitude: CaptureAttitude?
    private(set) var isRunning = false

    init(attitude: CaptureAttitude? = CaptureAttitude(pitch: 0, tilt: 0, heading: 0)) {
        self.attitude = attitude
    }

    func start() {
        isRunning = true
    }

    func stop() {
        isRunning = false
    }
}
