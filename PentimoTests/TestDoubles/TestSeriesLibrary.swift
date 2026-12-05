import Foundation
@testable import Pentimo
import SwiftData

/// A ``SeriesLibrary`` with an in-memory photo library and database, for tests.
struct TestSeriesLibrary {
    let photos = InMemoryPhotoLibraryService()
    let container = PersistenceController.makeContainer(inMemory: true)
    let defaults = UserDefaults(suiteName: "TestSeriesLibrary-\(UUID().uuidString)")!
    let library: SeriesLibrary

    init() {
        library = SeriesLibrary(
            store: SwiftDataSeriesStore(context: container.mainContext),
            photoLibrary: photos,
            defaults: defaults
        )
    }
}
