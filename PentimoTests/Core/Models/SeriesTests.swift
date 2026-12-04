import Foundation
@testable import Pentimo
import SwiftData
import Testing

@Suite("Series")
struct SeriesTests {
    @Test("Photos are sorted from oldest to newest")
    func photosByDateIsChronological() throws {
        let container = PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext
        let series = Series(name: "Garden")
        context.insert(series)

        let newer = SeriesPhoto(assetIdentifier: "B", capturedAt: Date(timeIntervalSince1970: 2_000))
        let older = SeriesPhoto(assetIdentifier: "A", capturedAt: Date(timeIntervalSince1970: 1_000))
        newer.series = series
        older.series = series
        try context.save()

        #expect(series.photosByDate.map(\.assetIdentifier) == ["A", "B"])
    }

    @Test("Deleting a series deletes its photo metadata")
    func deletingSeriesCascades() throws {
        let container = PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext
        let series = Series(name: "Garden")
        context.insert(series)
        SeriesPhoto(assetIdentifier: "A", capturedAt: .now).series = series
        try context.save()

        context.delete(series)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<SeriesPhoto>()) == 0)
    }
}
