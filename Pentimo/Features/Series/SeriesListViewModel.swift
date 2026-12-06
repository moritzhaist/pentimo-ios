import Foundation

/// State and actions of the series overview.
@Observable
final class SeriesListViewModel {
    let library: SeriesLibrary
    /// An error to show as an alert.
    var errorMessage: String?

    init(library: SeriesLibrary) {
        self.library = library
    }

    var series: [Series] {
        library.series
    }

    /// Renames a series and its album.
    func rename(_ series: Series, to name: String) async {
        do {
            try await library.rename(series, to: name)
        } catch {
            errorMessage = error.alertMessage
        }
    }

    /// Deletes a series; the photos stay in the library unless `deletingPhotos` is set.
    func delete(_ series: Series, deletingPhotos: Bool) async {
        do {
            try await library.delete(series, deletingPhotos: deletingPhotos)
        } catch {
            errorMessage = error.alertMessage
        }
    }
}
