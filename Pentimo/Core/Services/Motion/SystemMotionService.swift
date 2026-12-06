import CoreMotion
import simd

/// ``MotionService`` backed by Core Motion.
///
/// Uses the gyroscope-stabilised device motion with the compass as reference, so the heading stays
/// steady while the iPhone moves. Readings are smoothed lightly, so the level does not jitter.
@Observable
final class SystemMotionService: MotionService {
    private(set) var attitude: CaptureAttitude?

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var isRunning = false

    /// How strongly new readings count (0…1); lower is smoother but slower.
    nonisolated private static let smoothing = 0.25
    /// 30 readings per second are enough for a smooth level and cost little power.
    private static let updateInterval = 1.0 / 30

    func start() {
        guard !isRunning, manager.isDeviceMotionAvailable else { return }
        isRunning = true
        manager.deviceMotionUpdateInterval = Self.updateInterval
        let frames = CMMotionManager.availableAttitudeReferenceFrames()
        let usesCompass = frames.contains(.xMagneticNorthZVertical)
        manager.startDeviceMotionUpdates(
            using: usesCompass ? .xMagneticNorthZVertical : .xArbitraryCorrectedZVertical,
            to: .main,
            withHandler: Self.makeHandler(for: self, usesCompass: usesCompass)
        )
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopDeviceMotionUpdates()
        attitude = nil
    }

    /// Built outside the main actor so the closure is not main-actor isolated; Core Motion calls it on
    /// the main queue, where it hops back with `assumeIsolated`.
    nonisolated private static func makeHandler(
        for service: SystemMotionService,
        usesCompass: Bool
    ) -> CMDeviceMotionHandler {
        { [weak service] motion, _ in
            guard let motion else { return }
            let gravity = SIMD3(motion.gravity.x, motion.gravity.y, motion.gravity.z)
            let quaternion = motion.attitude.quaternion
            let rotation = usesCompass
                ? simd_quatd(ix: quaternion.x, iy: quaternion.y, iz: quaternion.z, r: quaternion.w)
                : nil
            let reading = CaptureAttitude.from(gravity: gravity, rotation: rotation)
            MainActor.assumeIsolated {
                service?.update(with: reading)
            }
        }
    }

    private func update(with reading: CaptureAttitude?) {
        guard let reading else { return }
        guard let previous = attitude else {
            attitude = reading
            return
        }
        attitude = Self.smoothed(previous: previous, reading: reading)
    }

    /// Blends a new reading into the previous attitude; directions are blended along the shorter way round.
    nonisolated static func smoothed(previous: CaptureAttitude, reading: CaptureAttitude) -> CaptureAttitude {
        let factor = smoothing
        var result = reading
        result.pitch = previous.pitch + (reading.pitch - previous.pitch) * factor
        if let tilt = reading.tilt, let previousTilt = previous.tilt, abs(tilt - previousTilt) < 30 {
            result.tilt = previousTilt + (tilt - previousTilt) * factor
        }
        if let heading = reading.heading, let previousHeading = previous.heading {
            let difference = CaptureAttitude.directionDifference(from: previousHeading, to: heading)
            result.heading = CaptureAttitude.normalizedDirection(previousHeading + difference * factor)
        }
        return result
    }
}
