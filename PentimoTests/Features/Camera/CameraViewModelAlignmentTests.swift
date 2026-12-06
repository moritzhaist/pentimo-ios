import Foundation
@testable import Pentimo
import Testing
import UIKit

@Suite("CameraViewModel alignment guide")
struct CameraViewModelAlignmentTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = TestSeriesLibrary()

    private func makeViewModel() async -> CameraViewModel {
        let viewModel = CameraViewModel(
            cameraService: camera,
            library: library.library,
            locationService: FixedLocationService(),
            defaults: library.defaults
        )
        await viewModel.start()
        return viewModel
    }

    private func image(width: CGFloat, height: CGFloat) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: height)).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    @Test("A 3:4 reference starts the comparison, removing it stops it")
    func startsAndStops() async {
        let viewModel = await makeViewModel()

        await viewModel.useReference(image: image(width: 30, height: 40), assetIdentifier: nil)
        #expect(camera.frameConsumer != nil)

        viewModel.removeReference()
        #expect(camera.frameConsumer == nil)
        #expect(viewModel.alignmentGuidance == nil)
    }

    @Test("A reference that does not cover the camera image is not compared")
    func otherAspectRatio() async {
        let viewModel = await makeViewModel()

        await viewModel.useReference(image: image(width: 40, height: 40), assetIdentifier: nil)

        #expect(camera.frameConsumer == nil)
    }

    @Test("Held sideways, an upright reference is not compared; turned with it, it is")
    func holding() async {
        let viewModel = await makeViewModel()
        await viewModel.useReference(image: image(width: 30, height: 40), assetIdentifier: nil)

        await viewModel.updateHolding(.landscapeLeft)
        #expect(camera.frameConsumer == nil)

        await viewModel.updateHolding(.portrait)
        #expect(camera.frameConsumer != nil)
    }

    @Test("Switching the guide off stops the comparison and is remembered")
    func toggle() async {
        let viewModel = await makeViewModel()
        await viewModel.useReference(image: image(width: 30, height: 40), assetIdentifier: nil)

        await viewModel.toggleAlignmentGuide()

        #expect(camera.frameConsumer == nil)
        #expect(library.defaults.object(forKey: CameraViewModel.alignmentGuideKey) as? Bool == false)
    }
}
