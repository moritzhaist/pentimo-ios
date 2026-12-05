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
}
