import Foundation
@testable import Pentimo
import Testing
import UIKit

@Suite("CameraViewModel attitude")
struct CameraViewModelAttitudeTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = TestSeriesLibrary()
    private let motion = FixedMotionService(attitude: CaptureAttitude(pitch: 3, tilt: -1, heading: 120))

    private func makeViewModel() -> CameraViewModel {
        CameraViewModel(
            cameraService: camera,
            library: library.library,
            locationService: FixedLocationService(),
            motionService: motion,
            defaults: library.defaults
        )
    }

    private func sampleImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 30, height: 40)).image { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 30, height: 40))
        }
    }

    @Test("Starting and stopping the camera starts and stops the motion sensors")
    func motionFollowsCamera() async {
        let viewModel = makeViewModel()

        await viewModel.start()
        #expect(motion.isRunning)

        viewModel.stop()
        #expect(!motion.isRunning)
    }

    @Test("A photo stores how the iPhone was held, and becomes the target of the level as reference")
    func storesAttitude() async throws {
        camera.photoData = try #require(sampleImage().pngData())
        let viewModel = makeViewModel()
        await viewModel.start()
        await viewModel.capture()
        // The iPhone moves between the shutter and saving; the attitude at the shutter counts.
        motion.attitude = CaptureAttitude(pitch: 40, tilt: 10, heading: 0)
        await viewModel.savePendingPhoto(to: .newSeries(name: "Tree"))

        let series = try #require(library.library.series.first)
        let stored = CaptureAttitude(pitch: 3, tilt: -1, heading: 120)
        #expect(series.latestPhoto?.attitude == stored)
        #expect(library.library.recentPhotos.first?.attitude == stored)

        await viewModel.startNewPhoto(in: series)

        #expect(viewModel.referenceAttitude == stored)
        #expect(viewModel.attitudeDeviation?.pitch == 37)
    }

    @Test("The level appears with the grid or a reference attitude only")
    func levelVisibility() async {
        let viewModel = makeViewModel()
        await viewModel.useReference(image: sampleImage(), assetIdentifier: "unknown")

        #expect(viewModel.referenceAttitude == nil)
        #expect(viewModel.attitudeDeviation == nil)

        viewModel.toggleGrid()

        #expect(viewModel.attitudeDeviation?.tilt == -1)
        #expect(viewModel.attitudeDeviation?.pitch == 3)
        #expect(viewModel.attitudeDeviation?.heading == nil)
    }

    @Test("Removing the reference forgets its attitude")
    func removeReference() async throws {
        camera.photoData = try #require(sampleImage().pngData())
        let viewModel = makeViewModel()
        await viewModel.start()
        await viewModel.capture()
        await viewModel.savePendingPhoto(to: .libraryOnly)
        await viewModel.useLastPhotoAsReference()
        #expect(viewModel.referenceAttitude != nil)

        viewModel.removeReference()

        #expect(viewModel.referenceAttitude == nil)
    }

    @Test("Recent photos saved by earlier versions load without attitude")
    func legacyRecentPhoto() throws {
        let json = #"[{"assetIdentifier":"A","capturedAt":0,"zoomFactor":1}]"#
        let photos = try JSONDecoder().decode([RecentPhoto].self, from: Data(json.utf8))

        #expect(photos.first?.attitude == nil)
    }
}
