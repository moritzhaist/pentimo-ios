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
    /// Where the photo was taken, if location access was allowed.
    var latitude: Double?
    var longitude: Double?
    /// How the iPhone was held, see ``CaptureAttitude``; `nil` for photos taken before this was stored.
    var pitch: Double?
    var tilt: Double?
    var heading: Double?
    /// The series this photo belongs to.
    var series: Series?

    init(
        assetIdentifier: String,
        capturedAt: Date,
        zoomFactor: Double? = nil,
        location: GeoCoordinate? = nil,
        attitude: CaptureAttitude? = nil
    ) {
        self.assetIdentifier = assetIdentifier
        self.capturedAt = capturedAt
        self.zoomFactor = zoomFactor
        self.latitude = location?.latitude
        self.longitude = location?.longitude
        self.pitch = attitude?.pitch
        self.tilt = attitude?.tilt
        self.heading = attitude?.heading
    }

    /// How the iPhone was held when the photo was taken, if known.
    var attitude: CaptureAttitude? {
        pitch.map { CaptureAttitude(pitch: $0, tilt: tilt, heading: heading) }
    }

    /// Where the photo was taken, if known.
    var location: GeoCoordinate? {
        guard let latitude, let longitude else { return nil }
        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }
}
