import Foundation
import simd

/// How the iPhone was held when a photo was taken: tilt up or down, tilt of the horizon and compass direction.
///
/// Stored with every photo taken with Pentimo, so the next photo of the same scene can be lined up
/// with a level that shows the difference.
nonisolated struct CaptureAttitude: Codable, Hashable, Sendable {
    /// How far the camera points up (positive) or down (negative), in degrees; 0 is level with the horizon.
    var pitch: Double
    /// How far the image is turned clockwise around the camera axis, in degrees (−45…45),
    /// measured from the nearest upright or sideways position.
    /// `nil` when the camera points almost straight up or down, where it has no meaning.
    var tilt: Double?
    /// The compass direction the camera points to, in degrees clockwise from magnetic north (0…360).
    /// `nil` without compass or when the camera points almost straight up or down.
    var heading: Double?

    /// Above this pitch (up or down), tilt and heading are not meaningful any more.
    static let steepPitch = 70.0

    /// Calculates the attitude from Core Motion readings.
    /// - Parameters:
    ///   - gravity: The gravity vector in device coordinates (x to the right, y to the top of the screen,
    ///     z out of the screen), as `CMDeviceMotion.gravity` reports it.
    ///   - rotation: The attitude relative to a reference frame whose x axis points to magnetic north and
    ///     z axis up (`xMagneticNorthZVertical`), or `nil` without compass.
    static func from(gravity: SIMD3<Double>, rotation: simd_quatd?) -> CaptureAttitude? {
        let length = simd_length(gravity)
        guard length > 0.1 else { return nil }
        let down = gravity / length
        // The camera looks along −z; "up" in the world is −gravity.
        let pitch = asin(min(max(down.z, -1), 1)) * 180 / .pi
        guard abs(pitch) < steepPitch else { return CaptureAttitude(pitch: pitch, tilt: nil, heading: nil) }
        return CaptureAttitude(
            pitch: pitch,
            tilt: screenTilt(down: down).tilt,
            heading: rotation.flatMap { heading(rotation: $0, down: down) }
        )
    }

    /// The clockwise rotation of the iPhone around the camera axis (as seen on the screen), split into the
    /// nearest multiple of 90° (how it is held) and the remaining tilt.
    static func screenTilt(down: SIMD3<Double>) -> (holding: Double, tilt: Double) {
        let angle = atan2(down.x, -down.y) * 180 / .pi
        let holding = (angle / 90).rounded() * 90
        return (holding, angle - holding)
    }

    /// The compass direction of the camera axis.
    private static func heading(rotation: simd_quatd, down: SIMD3<Double>) -> Double? {
        // Core Motion's quaternion convention is checked against gravity, which must point down
        // (−z) in the reference frame; this picks the right direction of the rotation.
        let candidates = [rotation, rotation.inverse]
        guard let toWorld = candidates.first(where: { $0.act(down).z < -0.9 }) else { return nil }
        let camera = toWorld.act(SIMD3(0, 0, -1))
        // x points north, z up, so y points west.
        let degrees = atan2(-camera.y, camera.x) * 180 / .pi
        return normalizedDirection(degrees)
    }

    /// An angle in 0..<360.
    static func normalizedDirection(_ degrees: Double) -> Double {
        let value = degrees.truncatingRemainder(dividingBy: 360)
        return value < 0 ? value + 360 : value
    }

    /// The shortest signed difference `to − from` between two directions, in −180…180.
    static func directionDifference(from start: Double, to end: Double) -> Double {
        var difference = (end - start).truncatingRemainder(dividingBy: 360)
        if difference > 180 { difference -= 360 }
        if difference < -180 { difference += 360 }
        return difference
    }
}

/// How far the current attitude is from the reference photo's, for the level on the camera screen.
nonisolated struct AttitudeDeviation: Equatable, Sendable {
    /// Degrees the image must be turned counter-clockwise to match (current tilt − target tilt); `nil` if unknown.
    var tilt: Double?
    /// Degrees the camera points higher than the target (current − target). Without a target the
    /// horizon is the target, so vertical lines stay parallel.
    var pitch: Double?
    /// Degrees the camera must turn clockwise (to the right) to match; `nil` without a target or compass.
    var heading: Double?

    /// Tolerances within which the attitude counts as matching.
    static let tiltTolerance = 1.0
    static let pitchTolerance = 1.5
    static let headingTolerance = 3.0

    /// Compares the current attitude with a target; without target, with the iPhone held straight
    /// (level horizon, camera pointing at the horizon).
    init(current: CaptureAttitude, target: CaptureAttitude?) {
        if let currentTilt = current.tilt {
            tilt = currentTilt - (target?.tilt ?? 0)
        }
        pitch = current.pitch - (target?.pitch ?? 0)
        if let target {
            if let currentHeading = current.heading, let targetHeading = target.heading {
                heading = CaptureAttitude.directionDifference(from: currentHeading, to: targetHeading)
            }
        }
    }

    var isTiltAligned: Bool { tilt.map { abs($0) <= Self.tiltTolerance } ?? true }
    var isPitchAligned: Bool { pitch.map { abs($0) <= Self.pitchTolerance } ?? true }
    var isHeadingAligned: Bool { heading.map { abs($0) <= Self.headingTolerance } ?? true }

    /// Whether everything that can be compared matches.
    var isAligned: Bool {
        tilt != nil && isTiltAligned && isPitchAligned && isHeadingAligned
    }
}
