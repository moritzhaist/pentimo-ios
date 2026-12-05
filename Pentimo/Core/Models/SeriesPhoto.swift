import Foundation
import SwiftData

/// Metadata for one photo of a ``Series``.
///
/// The image itself stays in the photo library; only its asset identifier is stored here.
@Model
final class SeriesPhoto {
    /// The `PHAsset.localIdentifier` of the photo in the photo library.
    var assetIdentifier: String = ""
    /// When the photo was taken.
    var capturedAt: Date = Date.now
    /// The zoom level the photo was taken with, as shown in the UI.
    var zoomFactor: Double?
    /// The series this photo belongs to.
    var series: Series?

    init(assetIdentifier: String, capturedAt: Date, zoomFactor: Double? = nil) {
        self.assetIdentifier = assetIdentifier
        self.capturedAt = capturedAt
        self.zoomFactor = zoomFactor
    }
}
