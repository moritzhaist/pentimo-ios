import Foundation
@testable import Pentimo
import Testing

@Suite("SeriesListViewModel")
struct SeriesListViewModelTests {
    private let test = TestSeriesLibrary()
    private let photo = CapturedPhoto(data: Data([1, 2, 3]), zoomFactor: 1)

    @Test("Declining iOS's delete confirmation shows no error")
    func cancelledDeleteShowsNoError() async throws {
        let series = try #require(try await test.library.save(photo, to: .newSeries(name: "Garden")))
        test.photos.deleteAssetsError = .cancelled
        let viewModel = SeriesListViewModel(library: test.library)

        await viewModel.delete(series, deletingPhotos: true)

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.series.count == 1)
    }

    @Test("A real failure while deleting is shown")
    func failedDeleteShowsError() async throws {
        let series = try #require(try await test.library.save(photo, to: .newSeries(name: "Garden")))
        test.photos.deleteAssetsError = .changeFailed
        let viewModel = SeriesListViewModel(library: test.library)

        await viewModel.delete(series, deletingPhotos: true)

        #expect(viewModel.errorMessage == PhotoLibraryError.changeFailed.message)
    }
}
