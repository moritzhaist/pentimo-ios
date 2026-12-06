import Foundation
@testable import Pentimo
import Testing

@Suite("RecentPhotosViewModel")
struct RecentPhotosViewModelTests {
    private let test = TestSeriesLibrary()
    private let photo = CapturedPhoto(data: Data([1, 2, 3]), zoomFactor: 1)

    @Test("Opens on the newest photo; older ones come before it")
    func opensOnNewest() async throws {
        try await test.library.save(photo, to: .libraryOnly)
        try await test.library.save(photo, to: .libraryOnly)

        let viewModel = RecentPhotosViewModel(library: test.library)

        #expect(viewModel.photos.count == 2)
        #expect(viewModel.selection == test.library.lastPhotoIdentifier)
        #expect(viewModel.photos.last?.id == viewModel.selection)
    }

    @Test("The photo on screen can be added to a series afterwards")
    func addToSeries() async throws {
        try await test.library.save(photo, to: .libraryOnly)
        let viewModel = RecentPhotosViewModel(library: test.library)
        #expect(viewModel.seriesNames.isEmpty)

        let added = await viewModel.addSelectedPhoto(to: .newSeries(name: "Garden"))

        #expect(added)
        #expect(viewModel.seriesNames == ["Garden"])
    }

    @Test("A quick second tap creates the new series only once")
    func doubleTapAddsOnce() async throws {
        try await test.library.save(photo, to: .libraryOnly)
        let viewModel = RecentPhotosViewModel(library: test.library)

        async let first = viewModel.addSelectedPhoto(to: .newSeries(name: "Garden"))
        async let second = viewModel.addSelectedPhoto(to: .newSeries(name: "Garden"))
        let results = await [first, second]

        #expect(results.filter { $0 }.count == 1)
        #expect(test.library.series.count == 1)
    }
}
