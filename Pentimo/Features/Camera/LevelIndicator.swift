import SwiftUI

/// A level in the middle of the camera image, like the one in the system Camera app.
///
/// Two short marks at the sides stand still; the line between them shows where the reference's horizon
/// lies right now: it turns when the iPhone is tilted sideways and moves up or down when the camera points
/// higher or lower than for the reference. A small arrow below shows which way to turn when the compass
/// direction differs. When everything matches, the line closes and turns green, and the iPhone taps lightly.
/// Without reference attitude it helps to hold the iPhone straight: level horizon and the camera
/// pointing at the horizon, so vertical lines stay parallel. An arrow at the side says which way to tilt.
struct LevelIndicator: View {
    let deviation: AttitudeDeviation
    /// Keeps the level upright to the user when the iPhone is held sideways.
    let iconRotation: Angle

    /// How many points the line moves per degree of pitch difference.
    private static let pointsPerDegree = 5.0
    private static let maxOffset = 70.0
    private static let lineLength = 84.0
    private static let markLength = 26.0
    private static let gap = 10.0

    var body: some View {
        let isAligned = deviation.isAligned
        let color: Color = isAligned ? .green : .white
        ZStack {
            HStack(spacing: isAligned ? 0 : Self.lineLength + 2 * Self.gap) {
                mark
                mark
            }
            .foregroundStyle(color)

            Capsule()
                .fill(color)
                .frame(width: isAligned ? Self.lineLength + 2 * Self.gap : Self.lineLength, height: 2)
                .rotationEffect(.degrees(-(deviation.tilt ?? 0)))
                .offset(y: lineOffset)

            if let heading = deviation.heading, !deviation.isHeadingAligned {
                HeadingHint(degrees: heading)
                    // Below the range the line moves in, so both never overlap.
                    .offset(y: Self.maxOffset + 14)
                    .transition(.opacity)
            }

            if let pitch = deviation.pitch, !deviation.isPitchAligned {
                PitchHint(degrees: pitch)
                    .offset(x: Self.markLength + Self.lineLength / 2 + Self.gap + 26)
                    .transition(.opacity)
            }
        }
        .shadow(color: .black.opacity(0.5), radius: 1)
        .frame(width: 2 * Self.markLength + Self.lineLength + 2 * Self.gap + 2 * 52, height: 2 * Self.maxOffset)
        .rotationEffect(iconRotation)
        .animation(.snappy, value: isAligned)
        .animation(.snappy, value: deviation.isHeadingAligned)
        .animation(.snappy, value: deviation.isPitchAligned)
        .animation(.snappy, value: iconRotation)
        .sensoryFeedback(.alignment, trigger: isAligned) { _, aligned in aligned }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level")
        .accessibilityValue(accessibilityDescription)
    }

    private var mark: some View {
        Capsule()
            .frame(width: Self.markLength, height: 2)
    }

    /// Positive pitch difference (camera points higher than the reference) moves the reference horizon down.
    private var lineOffset: Double {
        let offset = (deviation.pitch ?? 0) * Self.pointsPerDegree
        return min(max(offset, -Self.maxOffset), Self.maxOffset)
    }

    private var accessibilityDescription: Text {
        if deviation.isAligned {
            return Text("Aligned")
        }
        var parts: [String] = []
        if let tilt = deviation.tilt, !deviation.isTiltAligned {
            parts.append(String(localized: "Tilted \(Int(abs(tilt).rounded()))°"))
        }
        if let pitch = deviation.pitch, !deviation.isPitchAligned {
            parts.append(pitch > 0
                ? String(localized: "Point \(Int(abs(pitch).rounded()))° lower")
                : String(localized: "Point \(Int(abs(pitch).rounded()))° higher"))
        }
        if let heading = deviation.heading, !deviation.isHeadingAligned {
            parts.append(heading > 0
                ? String(localized: "Turn \(Int(abs(heading).rounded()))° right")
                : String(localized: "Turn \(Int(abs(heading).rounded()))° left"))
        }
        return Text(parts.joined(separator: ", "))
    }
}

/// An arrow up or down with degrees: which way to tilt the iPhone forwards or backwards to point
/// as high as the reference, or straight at the horizon without one.
private struct PitchHint: View {
    /// Current minus target pitch: positive means the camera points too high.
    let degrees: Double

    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: degrees > 0 ? "chevron.down" : "chevron.up")
            Text("\(Int(abs(degrees).rounded()))°")
                .monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white)
    }
}

/// "‹ 4°" or "4° ›": which way to turn to face the reference's compass direction.
private struct HeadingHint: View {
    let degrees: Double

    var body: some View {
        let label = Text("\(Int(abs(degrees).rounded()))°").monospacedDigit()
        HStack(spacing: 2) {
            if degrees < 0 {
                Image(systemName: "chevron.left")
                label
            } else {
                label
                Image(systemName: "chevron.right")
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white)
    }
}

#Preview {
    ZStack {
        Color.gray
        VStack(spacing: 40) {
            LevelIndicator(
                deviation: AttitudeDeviation(
                    current: CaptureAttitude(pitch: 4, tilt: 6, heading: 80),
                    target: CaptureAttitude(pitch: 0, tilt: 0, heading: 90)
                ),
                iconRotation: .zero
            )
            LevelIndicator(
                deviation: AttitudeDeviation(
                    current: CaptureAttitude(pitch: 0, tilt: 0.2, heading: 90),
                    target: CaptureAttitude(pitch: 0, tilt: 0, heading: 90)
                ),
                iconRotation: .zero
            )
        }
    }
}
