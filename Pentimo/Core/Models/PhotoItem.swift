import Foundation

/// What the photo viewer needs to know about a photo, whether it belongs to a series or not.
/// Not `Identifiable`: SwiftData's `@Model` already adds that conformance to `SeriesPhoto`, and
/// restating it here links twice. Photos are identified by ``assetIdentifier``.
protocol PhotoItem {
    /// The `PHAsset.localIdentifier` of the photo in the photo library.
    var assetIdentifier: String { get }
    var capturedAt: Date { get }
    /// The zoom level the photo was taken with, as shown in the UI.
    var zoomFactor: Double? { get }
    /// Where the photo was taken, if known.
    var location: GeoCoordinate? { get }
}

extension RecentPhoto: PhotoItem {}
extension SeriesPhoto: PhotoItem {}
