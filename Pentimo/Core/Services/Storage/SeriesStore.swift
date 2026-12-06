import Foundation
import SwiftData

/// Saving the series metadata failed.
struct StorageError: Error, Equatable {
    var message: String {
        String(localized: "Your series could not be saved. Check that there is enough free space.")
    }
}

/// Persistent storage of series and their photo metadata.
protocol SeriesStore: AnyObject {
    /// All series, most recently used first.
    func allSeries() -> [Series]

    /// Adds a new series.
    func insert(_ series: Series)

    /// Adds a photo to a series.
    func insert(_ photo: SeriesPhoto, into series: Series)

    /// Deletes a series and its photo metadata.
    func delete(_ series: Series)

    /// Deletes the metadata of one photo.
    func delete(_ photo: SeriesPhoto)

    /// Writes pending changes.
    func save() throws(StorageError)
}

/// ``SeriesStore`` backed by SwiftData.
final class SwiftDataSeriesStore: SeriesStore {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func allSeries() -> [Series] {
        let series = (try? context.fetch(FetchDescriptor<Series>())) ?? []
        return series.sorted { $0.lastActivity > $1.lastActivity }
    }

    func insert(_ series: Series) {
        context.insert(series)
    }

    func insert(_ photo: SeriesPhoto, into series: Series) {
        context.insert(photo)
        photo.series = series
    }

    func delete(_ series: Series) {
        context.delete(series)
    }

    func delete(_ photo: SeriesPhoto) {
        context.delete(photo)
    }

    func save() throws(StorageError) {
        do {
            try context.save()
        } catch {
            throw StorageError()
        }
    }
}
