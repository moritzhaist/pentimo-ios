import Foundation
@testable import Pentimo
import simd
import Testing

@Suite("CaptureAttitude")
struct CaptureAttitudeTests {
    /// The attitude of an upright iPhone whose camera faces north: columns are the device axes in the
    /// reference frame (x north, y west, z up).
    private let facingNorth = simd_quatd(simd_double3x3(columns: (
        SIMD3(0, -1, 0), // device x (right) points east
        SIMD3(0, 0, 1), // device y (top) points up
        SIMD3(-1, 0, 0) // device z (out of the screen) points south, so the camera faces north
    )))

    private func gravity(tiltedClockwise degrees: Double, pitchedUp pitch: Double = 0) -> SIMD3<Double> {
        let tilt = degrees * .pi / 180
        let elevation = pitch * .pi / 180
        return SIMD3(sin(tilt) * cos(elevation), -cos(tilt) * cos(elevation), sin(elevation))
    }

    @Test("An upright iPhone pointing at the horizon is level")
    func upright() throws {
        let attitude = try #require(CaptureAttitude.from(gravity: SIMD3(0, -1, 0), rotation: nil))

        #expect(abs(attitude.pitch) < 0.001)
        #expect(abs(try #require(attitude.tilt)) < 0.001)
        #expect(attitude.heading == nil)
    }

    @Test("Turning the iPhone clockwise gives a positive tilt")
    func tiltClockwise() throws {
        let attitude = try #require(CaptureAttitude.from(gravity: gravity(tiltedClockwise: 5), rotation: nil))

        #expect(abs(try #require(attitude.tilt) - 5) < 0.001)
    }

    @Test("Sideways, the tilt is measured from the sideways position")
    func landscape() throws {
        let attitude = try #require(CaptureAttitude.from(gravity: gravity(tiltedClockwise: 87), rotation: nil))

        #expect(abs(try #require(attitude.tilt) + 3) < 0.001)
        #expect(CaptureAttitude.screenTilt(down: gravity(tiltedClockwise: 87)).holding == 90)
    }

    @Test("Pointing the camera up gives a positive pitch")
    func pitchUp() throws {
        let attitude = try #require(CaptureAttitude.from(gravity: gravity(tiltedClockwise: 0, pitchedUp: 12), rotation: nil))

        #expect(abs(attitude.pitch - 12) < 0.001)
    }

    @Test("Pointing almost straight down has no tilt or heading")
    func steep() throws {
        let attitude = try #require(CaptureAttitude.from(gravity: SIMD3(0, -0.1, -0.99), rotation: facingNorth))

        #expect(attitude.pitch < -80)
        #expect(attitude.tilt == nil)
        #expect(attitude.heading == nil)
    }

    @Test("The heading is the compass direction of the camera, whichever quaternion convention is used")
    func heading() throws {
        let east = simd_quatd(angle: -.pi / 2, axis: SIMD3(0, 0, 1)) * facingNorth
        let down = SIMD3<Double>(0, -1, 0)

        let north = try #require(CaptureAttitude.from(gravity: down, rotation: facingNorth)?.heading)
        let eastHeading = try #require(CaptureAttitude.from(gravity: down, rotation: east)?.heading)
        let eastInverse = try #require(CaptureAttitude.from(gravity: down, rotation: east.inverse)?.heading)

        #expect(abs(CaptureAttitude.directionDifference(from: 0, to: north)) < 0.001)
        #expect(abs(eastHeading - 90) < 0.001)
        #expect(abs(eastInverse - 90) < 0.001)
    }

    @Test("Direction differences take the shorter way round")
    func directionDifference() {
        #expect(CaptureAttitude.directionDifference(from: 350, to: 10) == 20)
        #expect(CaptureAttitude.directionDifference(from: 10, to: 350) == -20)
        #expect(CaptureAttitude.normalizedDirection(-30) == 330)
    }

    @Test("Smoothing blends headings across north")
    func smoothingAcrossNorth() throws {
        let previous = CaptureAttitude(pitch: 0, tilt: 0, heading: 358)
        let reading = CaptureAttitude(pitch: 4, tilt: 2, heading: 2)

        let result = SystemMotionService.smoothed(previous: previous, reading: reading)

        #expect(abs(try #require(result.heading) - 359) < 0.001)
        #expect(abs(result.pitch - 1) < 0.001)
    }
}

@Suite("AttitudeDeviation")
struct AttitudeDeviationTests {
    @Test("Without a target, the iPhone must be held straight: level horizon, camera at the horizon")
    func levelOnly() {
        let tiltedForward = AttitudeDeviation(current: CaptureAttitude(pitch: 20, tilt: 0.5, heading: 40), target: nil)
        let straight = AttitudeDeviation(current: CaptureAttitude(pitch: -1, tilt: 0.5, heading: 40), target: nil)

        #expect(tiltedForward.pitch == 20)
        #expect(tiltedForward.heading == nil)
        #expect(!tiltedForward.isAligned)
        #expect(straight.isAligned)
    }

    @Test("With a target, pitch, tilt and heading must all match")
    func withTarget() {
        let target = CaptureAttitude(pitch: 5, tilt: 2, heading: 350)

        let off = AttitudeDeviation(current: CaptureAttitude(pitch: 9, tilt: 2, heading: 5), target: target)
        let matching = AttitudeDeviation(current: CaptureAttitude(pitch: 5.5, tilt: 2.4, heading: 352), target: target)

        #expect(off.pitch == 4)
        #expect(off.heading == -15)
        #expect(!off.isAligned)
        #expect(matching.isAligned)
    }

    @Test("A target without compass direction ignores the heading")
    func noHeading() {
        let deviation = AttitudeDeviation(
            current: CaptureAttitude(pitch: 0, tilt: 0, heading: 100),
            target: CaptureAttitude(pitch: 0, tilt: 0, heading: nil)
        )

        #expect(deviation.heading == nil)
        #expect(deviation.isAligned)
    }
}
