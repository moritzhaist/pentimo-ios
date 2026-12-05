import CoreGraphics
import Foundation

/// One selectable zoom step, such as "0.5×" or "2×".
nonisolated struct ZoomLevel: Hashable, Sendable {
    /// The factor shown to the user, relative to the main (wide-angle) camera.
    let displayFactor: Double
    /// The factor passed to `AVCaptureDevice.videoZoomFactor`.
    let deviceFactor: CGFloat

    /// The main camera without zoom.
    static let standard = ZoomLevel(displayFactor: 1, deviceFactor: 1)

    /// A short label such as "0.5", "1" or "2", as shown on the zoom buttons.
    var label: String {
        displayFactor.formatted(.number.precision(.fractionLength(0...1)))
    }

    /// Calculates the zoom steps offered for a camera, matching the system Camera app.
    ///
    /// Every physical lens becomes one step. If the camera has no lens at 2×,
    /// a 2× step (cropped from the main camera) is added.
    ///
    /// - Parameters:
    ///   - switchOverFactors: The device zoom factors at which a multi-lens camera switches
    ///     to the next lens (`virtualDeviceSwitchOverVideoZoomFactors`); empty for a single lens.
    ///   - displayMultiplier: Converts device factors to displayed factors
    ///     (`displayVideoZoomFactorMultiplier`, for example 0.5 when the ultra-wide lens is the base).
    ///   - maxDeviceFactor: The highest zoom factor the camera supports.
    static func levels(
        switchOverFactors: [Double],
        displayMultiplier: Double,
        maxDeviceFactor: Double
    ) -> [ZoomLevel] {
        let lensFactors = [1.0] + switchOverFactors
        var levels = lensFactors.map {
            ZoomLevel(displayFactor: rounded($0 * displayMultiplier), deviceFactor: CGFloat($0))
        }
        let cropFactor = 2 / displayMultiplier
        if !levels.contains(where: { $0.displayFactor == 2 }), cropFactor <= maxDeviceFactor {
            levels.append(ZoomLevel(displayFactor: 2, deviceFactor: CGFloat(cropFactor)))
        }
        return levels
            .filter { Double($0.deviceFactor) <= maxDeviceFactor }
            .sorted { $0.displayFactor < $1.displayFactor }
    }

    /// The level in `levels` closest to a displayed factor, for example to restore
    /// the zoom saved with a series on a different iPhone.
    static func closest(to displayFactor: Double, in levels: [ZoomLevel]) -> ZoomLevel? {
        levels.min { abs($0.displayFactor - displayFactor) < abs($1.displayFactor - displayFactor) }
    }

    /// The range of displayed zoom factors that pinching and the zoom dial can reach.
    ///
    /// It starts at the widest lens and ends at the camera's maximum, but at most at 10×
    /// (or 2.5 times the longest lens, whichever is higher), like the digital zoom of the system Camera app.
    static func displayRange(levels: [ZoomLevel], maxDeviceFactor: Double, displayMultiplier: Double) -> ClosedRange<Double> {
        let lower = levels.first?.displayFactor ?? 1
        let longestLens = levels.last?.displayFactor ?? 1
        let upper = min(maxDeviceFactor * displayMultiplier, max(10, longestLens * 2.5))
        return lower...max(lower, upper)
    }

    /// A zoom level for any displayed factor, for example while pinching.
    /// - Parameter levels: The camera's lens levels; they define how displayed and device factors relate.
    static func continuous(displayFactor: Double, in levels: [ZoomLevel]) -> ZoomLevel {
        guard let base = levels.first, base.displayFactor > 0 else {
            return ZoomLevel(displayFactor: displayFactor, deviceFactor: CGFloat(displayFactor))
        }
        let multiplier = base.displayFactor / Double(base.deviceFactor)
        return ZoomLevel(displayFactor: displayFactor, deviceFactor: CGFloat(displayFactor / multiplier))
    }

    /// The lens button that stands for this zoom: the longest lens that is not longer than the zoom.
    /// At 1.4× this is the 1× lens, at 3× the 2× lens.
    func lens(in levels: [ZoomLevel]) -> ZoomLevel? {
        levels.last { $0.displayFactor <= displayFactor + 0.05 } ?? levels.first
    }

    /// Rounds to one decimal so that 0.4999 shows as 0.5.
    private static func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
