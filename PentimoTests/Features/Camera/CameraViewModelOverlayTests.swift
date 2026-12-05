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

@Suite("CameraViewModel experimental overlay styles")
struct CameraViewModelOverlayStyleTests {
    private let library = TestSeriesLibrary()

    private func makeViewModel() async -> CameraViewModel {
        let viewModel = CameraViewModel(
            cameraService: CameraServiceStub(authorization: .authorized),
            library: library.library,
            locationService: FixedLocationService(),
            defaults: library.defaults
        )
        let image = UIGraphicsImageRenderer(size: CGSize(width: 30, height: 40)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 30, height: 40))
        }
        await viewModel.useReference(image: image, assetIdentifier: nil)
        return viewModel
    }

    @Test("Experimental styles show the photo fully, whatever the slider says", arguments: [OverlayStyle.wipe, .blink, .difference])
    func experimentalStylesIgnoreSlider(style: OverlayStyle) async {
        let viewModel = await makeViewModel()
        viewModel.overlayOpacity = 0.3

        await viewModel.setOverlayStyle(style)

        #expect(viewModel.overlayImage === viewModel.reference?.image)
        #expect(viewModel.effectiveOverlayOpacity == 1)
        viewModel.toggleOverlayVisibility()
        #expect(viewModel.effectiveOverlayOpacity == 0)
    }

    @Test("The wipe starts in the middle")
    func wipeStartsCentered() async {
        let viewModel = await makeViewModel()
        viewModel.wipePosition = 0.9

        await viewModel.setOverlayStyle(.wipe)

        #expect(viewModel.wipePosition == 0.5)
    }

    @Test("Back from an experimental style, the slider applies again")
    func backToPhoto() async {
        let viewModel = await makeViewModel()
        viewModel.overlayOpacity = 0.3
        await viewModel.setOverlayStyle(.difference)

        await viewModel.setOverlayStyle(.photo)

        #expect(viewModel.effectiveOverlayOpacity == 0.3)
    }
}
