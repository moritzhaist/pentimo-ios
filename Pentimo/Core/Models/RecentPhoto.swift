import Foundation

/// A photo taken with Pentimo, remembered so it can be viewed again from the camera
/// and added to a series later, whether or not it went into a series right away.
nonisolated struct RecentPhoto: Codable, Hashable, Identifiable, Sendable {
    /// The `PHAsset.localIdentifier` of the photo in the photo library.
    let assetIdentifier: String
    let capturedAt: Date
    /// The zoom level the photo was taken with, as shown in the UI.
    let zoomFactor: Double?
    let latitude: Double?
    let longitude: Double?
    /// How the iPhone was held (tilt, compass direction); `nil` for photos taken before this was stored.
    let attitude: CaptureAttitude?

    var id: String { assetIdentifier }

    init(
        assetIdentifier: String,
        capturedAt: Date,
        zoomFactor: Double?,
        location: GeoCoordinate?,
        attitude: CaptureAttitude? = nil
    ) {
        self.assetIdentifier = assetIdentifier
        self.capturedAt = capturedAt
        self.zoomFactor = zoomFactor
        latitude = location?.latitude
        longitude = location?.longitude
        self.attitude = attitude
    }

    /// Where the photo was taken, if known.
    var location: GeoCoordinate? {
        guard let latitude, let longitude else { return nil }
        return GeoCoordinate(latitude: latitude, longitude: longitude)
    }
}
