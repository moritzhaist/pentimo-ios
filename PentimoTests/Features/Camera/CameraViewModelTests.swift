import Foundation
@testable import Pentimo
import Testing

@Suite("CameraViewModel")
struct CameraViewModelTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = InMemoryPhotoLibraryService()
    private let defaults = UserDefaults(suiteName: "CameraViewModelTests-\(UUID().uuidString)")!

    private func makeViewModel() -> CameraViewModel {
        CameraViewModel(cameraService: camera, photoLibraryService: library, defaults: defaults)
    }

    @Test("Starting with permission runs the camera and reads its zoom levels")
    func startRunsCamera() async {
        let viewModel = makeViewModel()

        await viewModel.start()

        #expect(viewModel.status == .running)
        #expect(camera.isRunning)
        #expect(viewModel.zoomLevels.map(\.displayFactor) == [0.5, 1, 2])
        #expect(viewModel.currentZoom.displayFactor == 1)
    }

    @Test("Without permission the camera is not started and Settings is offered")
    func deniedShowsSettings() async {
        camera.authorization = .denied
        let viewModel = makeViewModel()

        await viewModel.start()

        #expect(!camera.isRunning)
        guard case let .unavailable(_, canOpenSettings) = viewModel.status else {
            Issue.record("Expected unavailable status")
            return
        }
        #expect(canOpenSettings)
    }

    @Test("Permission is requested when not yet decided")
    func requestsPermission() async {
        camera.authorization = .notDetermined
        let viewModel = makeViewModel()

        await viewModel.start()

        #expect(viewModel.status == .running)
    }

    @Test("A failing camera shows its error")
    func startFailure() async {
        camera.startError = .unavailable
        let viewModel = makeViewModel()

        await viewModel.start()

        #expect(viewModel.status == .unavailable(message: CameraError.unavailable.message, canOpenSettings: false))
    }

    @Test("Flash cycles off, auto, on")
    func flashCycles() {
        let viewModel = makeViewModel()

        viewModel.cycleFlashMode()
        #expect(viewModel.flashMode == .auto)
        viewModel.cycleFlashMode()
        #expect(viewModel.flashMode == .on)
        viewModel.cycleFlashMode()
        #expect(viewModel.flashMode == .off)
    }

    @Test("Selecting a zoom level passes it to the camera")
    func selectZoom() async {
        let viewModel = makeViewModel()
        await viewModel.start()

        viewModel.selectZoom(viewModel.zoomLevels[2])

        #expect(camera.currentZoom.displayFactor == 2)
        #expect(viewModel.currentZoom.displayFactor == 2)
    }
}
