import Foundation
@testable import Pentimo
import Testing

@Suite("SeriesLibrary")
struct SeriesLibraryTests {
    private let test = TestSeriesLibrary()
    private var library: SeriesLibrary { test.library }
    private let photo = CapturedPhoto(data: Data([1, 2, 3]), zoomFactor: 2)

    @Test("A new series gets an album with its name")
    func createSeriesCreatesAlbum() async throws {
        let series = try await library.createSeries(named: "  Garden ")

        #expect(series.name == "Garden")
        let album = try #require(series.albumIdentifier)
        #expect(test.photos.albums[album]?.name == "Garden")
        #expect(library.series.count == 1)
    }

    @Test("Saving to a series adds the photo to the album and remembers the zoom")
    func saveToSeries() async throws {
        let series = try await library.createSeries(named: "Garden")

        try await library.save(photo, to: .series(series))

        #expect(series.photoCount == 1)
        #expect(series.zoomFactor == 2)
        let album = try #require(series.albumIdentifier)
        #expect(test.photos.albums[album]?.assets == [series.latestPhoto?.assetIdentifier].compactMap { $0 })
        #expect(library.lastPhotoIdentifier == series.latestPhoto?.assetIdentifier)
    }

    @Test("Save only creates no series")
    func saveOnly() async throws {
        let result = try await library.save(photo, to: .libraryOnly)

        #expect(result == nil)
        #expect(library.series.isEmpty)
        #expect(test.photos.photos.count == 1)
    }

    @Test("Renaming renames the album too")
    func rename() async throws {
        let series = try await library.createSeries(named: "Old")

        try await library.rename(series, to: "New")

        #expect(series.name == "New")
        #expect(test.photos.albums[series.albumIdentifier ?? ""]?.name == "New")
    }

    @Test("Deleting a series keeps its photos unless asked", arguments: [false, true])
    func deleteSeries(deletingPhotos: Bool) async throws {
        let series = try await library.save(photo, to: .newSeries(name: "Garden"))
        let unwrapped = try #require(series)

        try await library.delete(unwrapped, deletingPhotos: deletingPhotos)

        #expect(library.series.isEmpty)
        #expect(test.photos.albums.isEmpty)
        #expect(test.photos.photos.count == (deletingPhotos ? 0 : 1))
    }

    @Test("Declining to delete the photos keeps the series and is not an error to show")
    func deleteCancelled() async throws {
        let series = try #require(try await library.save(photo, to: .newSeries(name: "Garden")))
        test.photos.deleteAssetsError = .cancelled

        await #expect(throws: SeriesLibraryError(.cancelled)) {
            try await library.delete(series, deletingPhotos: true)
        }
        #expect(library.series.count == 1)
        #expect(SeriesLibraryError(.cancelled).alertMessage == nil)
        #expect(SeriesLibraryError(.changeFailed).alertMessage != nil)
    }

    @Test("Removing a photo takes it out of series and album, not the library")
    func removePhoto() async throws {
        let series = try #require(try await library.save(photo, to: .newSeries(name: "Garden")))
        let seriesPhoto = try #require(series.latestPhoto)

        try await library.remove(seriesPhoto, from: series)

        #expect(series.photoCount == 0)
        #expect(test.photos.albums[series.albumIdentifier ?? ""]?.assets.isEmpty == true)
        #expect(test.photos.photos.count == 1)
    }

    @Test("Series are sorted by their latest photo")
    func sortedByActivity() async throws {
        let older = try await library.createSeries(named: "Older")
        let newer = try await library.createSeries(named: "Newer")
        try await library.save(photo, to: .series(newer), capturedAt: Date(timeIntervalSince1970: 1_000))
        try await library.save(photo, to: .series(older), capturedAt: Date(timeIntervalSinceNow: 10))

        #expect(library.series.map(\.name) == ["Older", "Newer"])
    }

    @Test("Suggested names skip existing ones")
    func suggestedName() async throws {
        _ = try await library.createSeries(named: String(localized: "Series 2"))

        #expect(library.suggestedName() == String(localized: "Series 3"))
    }

    @Test("Without photo access nothing is saved")
    func notAuthorized() async {
        test.photos.authorization = .denied

        await #expect(throws: SeriesLibraryError(PhotoLibraryError.notAuthorized)) {
            _ = try await library.save(photo, to: .libraryOnly)
        }
    }

    @Test("The location is stored with the photo")
    func storesLocation() async throws {
        let place = GeoCoordinate(latitude: 47.5, longitude: 9.7)

        let series = try #require(try await library.save(photo, to: .newSeries(name: "Lake"), location: place))

        #expect(series.latestPhoto?.location == place)
        #expect(series.photoLocations == [place])
    }

    @Test("A series with locations switched off stores none")
    func locationSwitchedOff() async throws {
        let series = try await library.createSeries(named: "Home")
        try library.setRecordsLocation(false, for: series)

        try await library.save(photo, to: .series(series), location: GeoCoordinate(latitude: 1, longitude: 2))

        #expect(series.latestPhoto?.location == nil)
    }

    @Test("Every photo is remembered as recent, newest first, also across launches")
    func recentPhotos() async throws {
        try await library.save(photo, to: .libraryOnly)
        try await library.save(photo, to: .newSeries(name: "Garden"))

        #expect(library.recentPhotos.count == 2)
        #expect(library.lastPhotoIdentifier == library.recentPhotos.first?.assetIdentifier)
        let reopened = SeriesLibrary(
            store: SwiftDataSeriesStore(context: test.container.mainContext),
            photoLibrary: test.photos,
            defaults: test.defaults
        )
        #expect(reopened.recentPhotos == library.recentPhotos)
        #expect(reopened.availableRecentPhotos().map(\.assetIdentifier) == library.recentPhotos.reversed().map(\.assetIdentifier))
    }

    @Test("A photo saved only to the library can be added to a series later, once")
    func addRecentPhotoLater() async throws {
        let place = GeoCoordinate(latitude: 47.5, longitude: 9.7)
        try await library.save(photo, to: .libraryOnly, location: place)
        let recent = try #require(library.recentPhotos.first)

        let series = try #require(try await library.add(recent, to: .newSeries(name: "Garden")))
        try await library.add(recent, to: .series(series))

        #expect(series.photoCount == 1)
        #expect(series.latestPhoto?.assetIdentifier == recent.assetIdentifier)
        #expect(series.latestPhoto?.location == place)
        #expect(series.zoomFactor == 2)
        #expect(library.series(containing: recent.assetIdentifier).map(\.name) == ["Garden"])
        #expect(test.photos.albums[series.albumIdentifier ?? ""]?.assets == [recent.assetIdentifier])
    }

    @Test("Photos deleted in the Photos app are not offered")
    func deletedRecentPhotosAreHidden() async throws {
        try await library.save(photo, to: .libraryOnly)
        let recent = try #require(library.recentPhotos.first)

        try await test.photos.deleteAssets([recent.assetIdentifier])

        #expect(library.availableRecentPhotos().isEmpty)
    }

    @Test("A photo can belong to several series")
    func photoInSeveralSeries() async throws {
        let garden = try #require(try await library.save(photo, to: .newSeries(name: "Garden")))
        let recent = try #require(library.recentPhotos.first)

        let walk = try #require(try await library.add(recent, to: .newSeries(name: "Walk")))

        #expect(library.series(containing: recent.assetIdentifier).count == 2)
        #expect(garden.photoCount == 1)
        #expect(walk.photoCount == 1)
        #expect(test.photos.albums[walk.albumIdentifier ?? ""]?.assets == [recent.assetIdentifier])
    }

    @Test("Deleting a series with its photos keeps photos that are also in another series")
    func deleteKeepsSharedPhotos() async throws {
        let garden = try #require(try await library.save(photo, to: .newSeries(name: "Garden")))
        let shared = try #require(library.recentPhotos.first)
        try await library.add(shared, to: .newSeries(name: "Walk"))
        try await library.save(photo, to: .series(garden))
        let onlyInGarden = try #require(library.recentPhotos.first)

        try await library.delete(garden, deletingPhotos: true)

        #expect(test.photos.photos[shared.assetIdentifier] != nil)
        #expect(test.photos.photos[onlyInGarden.assetIdentifier] == nil)
        #expect(library.series.map(\.name) == ["Walk"])
    }

    @Test("Photos deleted in the Photos app disappear from every series; an emptied series stays")
    func removesDeletedPhotos() async throws {
        let garden = try #require(try await library.save(photo, to: .newSeries(name: "Garden")))
        let first = try #require(library.recentPhotos.first)
        try await library.add(first, to: .newSeries(name: "Walk"))
        try await library.save(photo, to: .series(garden))
        let second = try #require(library.recentPhotos.first)
        library.startWatchingPhotoLibrary()

        test.photos.deleteInPhotosApp([second.assetIdentifier])

        #expect(garden.photoCount == 1)
        #expect(garden.latestPhoto?.assetIdentifier == first.assetIdentifier)
        #expect(library.removedPhotoCount == 1)
        #expect(!library.recentPhotos.contains { $0.assetIdentifier == second.assetIdentifier })

        test.photos.deleteInPhotosApp([first.assetIdentifier])

        #expect(library.series.count == 2)
        #expect(library.series.allSatisfy { $0.photoCount == 0 })
        #expect(library.removedPhotoCount == 2)
        library.acknowledgeRemovedPhotos()
        #expect(library.removedPhotoCount == 0)
    }

    @Test("With limited photo access nothing is removed, as unselected photos only look deleted")
    func limitedAccessKeepsPhotos() async throws {
        let garden = try #require(try await library.save(photo, to: .newSeries(name: "Garden")))
        test.photos.authorization = .limited
        let identifier = try #require(garden.latestPhoto?.assetIdentifier)

        test.photos.deleteInPhotosApp([identifier])

        #expect(library.removeDeletedPhotos() == 0)
        #expect(garden.photoCount == 1)
    }
}
