import Foundation
@testable import Pentimo
import Photos
import Testing

@Suite("System photo library service")
struct SystemPhotoLibraryServiceTests {
    /// Regression test: the change block used to be main-actor isolated and trapped when PhotoKit
    /// ran it on its background queue, which froze the app while saving a photo.
    @Test("The change block can run on a background queue, as PhotoKit does")
    func changeBlockRunsOffTheMainThread() async {
        let box = IdentifierBox()
        let block = SystemPhotoLibraryService.changeBlock(storingResultOf: { "asset-1" }, in: box)

        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                block()
                continuation.resume()
            }
        }

        #expect(box.value == "asset-1")
    }

    @Test("Declining the system confirmation counts as cancelled, not as a failure")
    func userCancelledIsCancelled() {
        #expect(SystemPhotoLibraryService.map(PHPhotosError(.userCancelled)) == .cancelled)
        #expect(SystemPhotoLibraryService.map(PHPhotosError(.accessUserDenied)) == .changeFailed)
        #expect(SystemPhotoLibraryService.map(CocoaError(.fileWriteOutOfSpace)) == .changeFailed)
    }
}
