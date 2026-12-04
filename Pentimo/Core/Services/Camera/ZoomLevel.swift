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

    /// Rounds to one decimal so that 0.4999 shows as 0.5.
    private static func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
