import Foundation

/// State and actions of the last-photo viewer: browse the photos taken with Pentimo
/// and add one to a series afterwards.
@Observable
final class RecentPhotosViewModel {
    let library: SeriesLibrary
    /// The photos still in the photo library, oldest first, so swiping right goes back in time.
    private(set) var photos: [RecentPhoto] = []
    /// The photo on screen.
    var selection: RecentPhoto.ID?
    /// An error to show as an alert.
    var errorMessage: String?
    /// Whether a photo is being added to a series; further requests are ignored meanwhile.
    private(set) var isAdding = false

    init(library: SeriesLibrary) {
        self.library = library
        reload()
    }

    /// Reads the photos again and shows the newest one.
    func reload() {
        photos = library.availableRecentPhotos()
        selection = photos.last?.id
    }

    /// The photo on screen.
    var selectedPhoto: RecentPhoto? {
        photos.first { $0.id == selection }
    }

    /// The series the photo on screen belongs to, by name.
    var seriesNames: [String] {
        guard let selection else { return [] }
        return library.series(containing: selection).map(\.name)
    }

    /// Adds the photo on screen to a series.
    /// - Returns: Whether it worked.
    @discardableResult
    func addSelectedPhoto(to destination: PhotoDestination) async -> Bool {
        // A quick second tap must not create the same new series twice.
        guard let photo = selectedPhoto, !isAdding else { return false }
        isAdding = true
        defer { isAdding = false }
        do {
            try await library.add(photo, to: destination)
            return true
        } catch {
            errorMessage = error.alertMessage
            return false
        }
    }
}
