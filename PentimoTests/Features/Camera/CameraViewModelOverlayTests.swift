import Foundation
@testable import Pentimo
import Testing
import UIKit

@Suite("CameraViewModel overlay")
struct CameraViewModelOverlayTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = TestSeriesLibrary()
    private let location = FixedLocationService()

    private func makeViewModel() -> CameraViewModel {
        CameraViewModel(cameraService: camera, library: library.library, locationService: location, defaults: library.defaults)
    }

    private func sampleImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 30, height: 40)).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 30, height: 40))
            UIColor.yellow.setFill()
            context.fill(CGRect(x: 10, y: 10, width: 10, height: 20))
        }
    }

    @Test("A reference is shown as photo with the slider opacity")
    func showsReference() async {
        let viewModel = makeViewModel()

        await viewModel.useReference(image: sampleImage(), assetIdentifier: "A")

        #expect(viewModel.reference?.assetIdentifier == "A")
        #expect(viewModel.overlayImage != nil)
        #expect(viewModel.effectiveOverlayOpacity == 0.5)
    }

    @Test("Outline mode computes the outlines")
    func outlineMode() async {
        let viewModel = makeViewModel()
        await viewModel.useReference(image: sampleImage(), assetIdentifier: nil)

        await viewModel.toggleOverlayStyle()

        #expect(viewModel.overlayStyle == .edges)
        #expect(viewModel.referenceEdges != nil)
        #expect(viewModel.overlayImage === viewModel.referenceEdges)
    }

    @Test("Hiding the reference sets its opacity to zero")
    func hideReference() async {
        let viewModel = makeViewModel()
        await viewModel.useReference(image: sampleImage(), assetIdentifier: nil)

        viewModel.toggleOverlayVisibility()

        #expect(viewModel.effectiveOverlayOpacity == 0)
    }

    @Test("The last photo taken becomes the reference")
    func lastPhotoAsReference() async throws {
        camera.photoData = try #require(sampleImage().pngData())
        let viewModel = makeViewModel()
        await viewModel.start()
        await viewModel.capture()
        await viewModel.savePendingPhoto(to: .libraryOnly)

        await viewModel.useLastPhotoAsReference()

        #expect(viewModel.reference?.assetIdentifier == library.library.lastPhotoIdentifier)
        #expect(viewModel.reference != nil)
    }

    @Test("Removing the reference resets the overlay")
    func removeReference() async {
        let viewModel = makeViewModel()
        await viewModel.useReference(image: sampleImage(), assetIdentifier: nil)
        await viewModel.toggleOverlayStyle()

        viewModel.removeReference()

        #expect(viewModel.reference == nil)
        #expect(viewModel.overlayStyle == .photo)
    }
}

@Suite("CameraViewModel deleted last photo")
struct CameraViewModelDeletedPhotoTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = TestSeriesLibrary()

    private func photoData(_ color: UIColor) throws -> Data {
        try #require(UIGraphicsImageRenderer(size: CGSize(width: 30, height: 40)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 30, height: 40))
        }.pngData())
    }

    @Test("When the last photo is deleted in the Photos app, the next newest takes its place")
    func fallsBackToNewestExisting() async throws {
        let viewModel = CameraViewModel(
            cameraService: camera,
            library: library.library,
            locationService: FixedLocationService(),
            defaults: library.defaults
        )
        await viewModel.start()
        camera.photoData = try photoData(.red)
        await viewModel.capture()
        await viewModel.savePendingPhoto(to: .libraryOnly)
        let older = try #require(library.library.lastPhotoIdentifier)
        camera.photoData = try photoData(.blue)
        await viewModel.capture()
        await viewModel.savePendingPhoto(to: .libraryOnly)
        let newer = try #require(library.library.lastPhotoIdentifier)

        library.photos.deleteInPhotosApp([newer])
        await viewModel.refreshLastPhotoThumbnail()

        #expect(library.library.lastPhotoIdentifier == older)
        #expect(viewModel.lastPhotoThumbnail != nil)
        await viewModel.useLastPhotoAsReference()
        #expect(viewModel.reference?.assetIdentifier == older)
        #expect(viewModel.errorMessage == nil)

        library.photos.deleteInPhotosApp([older])
        await viewModel.refreshLastPhotoThumbnail()

        #expect(!viewModel.canUseLastPhoto)
        #expect(viewModel.lastPhotoThumbnail == nil)
    }
}
