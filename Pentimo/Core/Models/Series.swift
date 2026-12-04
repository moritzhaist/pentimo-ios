import Foundation
import SwiftData

/// A series of photos of the same scene, taken over time.
@Model
final class Series {
    /// The name the user gave the series.
    var name: String = ""
    /// When the series was created.
    var createdAt: Date = Date.now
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
}
