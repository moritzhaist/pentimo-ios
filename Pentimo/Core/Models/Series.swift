import Foundation
import SwiftData

/// A series of photos of the same scene, taken over time.
@Model
final class Series {
    /// The name the user gave the series; also the name of its album.
    var name: String = ""
    /// When the series was created.
    var createdAt: Date = Date.now
    /// The local identifier of the series' album in the photo library.
    var albumIdentifier: String?
    /// The zoom level (as shown in the UI, for example 0.5 or 2) of the last photo,
    /// restored when the next photo of the series is taken.
    var zoomFactor: Double?
    /// Whether new photos of this series store where they were taken. Can be switched off per series.
    var recordsLocation: Bool = true
    /// The photos in this series. Deleting a series removes only Pentimo's metadata,
    /// never the photos in the photo library.
    @Relationship(deleteRule: .cascade, inverse: \SeriesPhoto.series)
    var photos: [SeriesPhoto]? = []

    init(name: String, createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }

    /// The photos ordered from oldest to newest.
    var photosByDate: [SeriesPhoto] {
        (photos ?? []).sorted { $0.capturedAt < $1.capturedAt }
    }

    /// The most recent photo, used as cover and as reference for the next photo.
    var latestPhoto: SeriesPhoto? {
        (photos ?? []).max { $0.capturedAt < $1.capturedAt }
    }

    /// The number of photos.
    var photoCount: Int {
        photos?.count ?? 0
    }

    /// The places of all photos that have one, oldest first.
    var photoLocations: [GeoCoordinate] {
        photosByDate.compactMap(\.location)
    }

    /// When the series was last added to, for sorting.
    var lastActivity: Date {
        latestPhoto?.capturedAt ?? createdAt
    }
}
