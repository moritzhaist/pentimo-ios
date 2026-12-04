import Foundation
import SwiftData

/// Metadata for one photo of a ``Series``.
///
/// The image itself stays in the photo library; only its asset identifier is stored here.
/// Location, weather and lens settings will be added with the metadata features.
@Model
final class SeriesPhoto {
    /// The `PHAsset.localIdentifier` of the photo in the photo library.
    var assetIdentifier: String = ""
    /// When the photo was taken.
    var capturedAt: Date = Date.now
    /// The series this photo belongs to.
    var series: Series?

    init(assetIdentifier: String, capturedAt: Date) {
        self.assetIdentifier = assetIdentifier
        self.capturedAt = capturedAt
    }
}
