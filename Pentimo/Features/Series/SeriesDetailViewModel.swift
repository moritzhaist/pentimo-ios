import Foundation

/// State and actions of one series: its photos, comparing two of them, and managing the series.
@Observable
final class SeriesDetailViewModel {
    let series: Series
    let library: SeriesLibrary
    /// An error to show as an alert.
    var errorMessage: String?
    /// Set when the series was deleted, so the screen can close.
    private(set) var isDeleted = false

    init(series: Series, library: SeriesLibrary) {
        self.series = series
        self.library = library
        // Photos deleted in the Photos app are removed before the grid shows gaps.
        library.startWatchingPhotoLibrary()
    }

    /// The photos from oldest to newest.
    var photos: [SeriesPhoto] {
        series.photosByDate
    }

    /// Two photos can be compared once the series has at least two.
    var canCompare: Bool {
        photos.count >= 2
    }

    /// Removes a photo from the series; it stays in the photo library.
    func remove(_ photo: SeriesPhoto) async {
        do {
            try await library.remove(photo, from: series)
        } catch {
            errorMessage = error.alertMessage
        }
    }

    /// Switches storing the location of new photos of this series on or off.
    func setRecordsLocation(_ recordsLocation: Bool) {
        do {
            try library.setRecordsLocation(recordsLocation, for: series)
        } catch {
            errorMessage = error.alertMessage
        }
    }

    func rename(to name: String) async {
        do {
            try await library.rename(series, to: name)
        } catch {
            errorMessage = error.alertMessage
        }
    }

    func delete(deletingPhotos: Bool) async {
        do {
            try await library.delete(series, deletingPhotos: deletingPhotos)
            isDeleted = true
        } catch {
            errorMessage = error.alertMessage
        }
    }
}
