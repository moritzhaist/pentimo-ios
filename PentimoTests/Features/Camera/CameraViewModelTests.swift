import Foundation
@testable import Pentimo
import Testing

@Suite("CameraViewModel")
struct CameraViewModelTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = TestSeriesLibrary()
    private let location = FixedLocationService()

    private func makeViewModel() -> CameraViewModel {
        CameraViewModel(cameraService: camera, library: library.library, locationService: location, defaults: library.defaults)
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

    @Test("Pinching zooms continuously within the camera's range and snaps to lenses")
    func pinchZoom() async {
        let viewModel = makeViewModel()
        await viewModel.start()

        viewModel.setZoomFactor(1.5)
        #expect(viewModel.currentZoom.displayFactor == 1.5)
        #expect(camera.currentZoom.deviceFactor == 3)
        #expect(viewModel.currentLens?.displayFactor == 1)

        viewModel.setZoomFactor(40)
        #expect(viewModel.currentZoom.displayFactor == 10)

        viewModel.setZoomFactor(0.1)
        #expect(viewModel.currentZoom.displayFactor == 0.5)

        viewModel.setZoomFactor(2.01)
        #expect(viewModel.currentZoom == viewModel.zoomLevels[2])
    }

    @Test("The grid setting is kept for the next launch")
    func gridIsRemembered() {
        let viewModel = makeViewModel()
        #expect(!viewModel.isGridVisible)

        viewModel.toggleGrid()

        #expect(viewModel.isGridVisible)
        #expect(makeViewModel().isGridVisible)
    }
}

@Suite("CameraViewModel capture")
struct CameraViewModelCaptureTests {
    private let camera = CameraServiceStub(authorization: .authorized)
    private let library = TestSeriesLibrary()
    private let location = FixedLocationService()

    private func makeStartedViewModel() async -> CameraViewModel {
        let viewModel = CameraViewModel(
            cameraService: camera,
            library: library.library,
            locationService: location,
            defaults: library.defaults
        )
        await viewModel.start()
        return viewModel
    }

    @Test("A photo waits for the user's choice before it is saved")
    func captureCreatesPendingPhoto() async {
        let viewModel = await makeStartedViewModel()

        await viewModel.capture()

        #expect(viewModel.pendingPhoto != nil)
        #expect(library.photos.photos.isEmpty)
    }

    @Test("Save Only puts the photo into the library without a series")
    func saveOnly() async {
        let viewModel = await makeStartedViewModel()
        await viewModel.capture()

        await viewModel.savePendingPhoto(to: .libraryOnly)

        #expect(viewModel.pendingPhoto == nil)
        #expect(library.photos.photos.count == 1)
        #expect(library.library.series.isEmpty)
        #expect(viewModel.activeSeries == nil)
    }

    @Test("Adding to a new series makes it the active series")
    func addToNewSeries() async {
        let viewModel = await makeStartedViewModel()
        await viewModel.capture()

        await viewModel.savePendingPhoto(to: .newSeries(name: "Garden"))

        #expect(viewModel.activeSeries?.name == "Garden")
        #expect(viewModel.activeSeries?.photoCount == 1)
    }

    @Test("The photo is saved with the current location")
    func savesLocation() async {
        let viewModel = await makeStartedViewModel()
        await viewModel.capture()

        await viewModel.savePendingPhoto(to: .newSeries(name: "Walk"))

        #expect(viewModel.activeSeries?.latestPhoto?.location == location.coordinate)
    }

    @Test("Without location access the photo is saved without a place")
    func savesWithoutLocation() async {
        location.authorization = .denied
        let viewModel = await makeStartedViewModel()
        await viewModel.capture()

        await viewModel.savePendingPhoto(to: .newSeries(name: "Walk"))

        #expect(viewModel.activeSeries?.photoCount == 1)
        #expect(viewModel.activeSeries?.latestPhoto?.location == nil)
    }

    @Test("A quick second tap saves the photo only once")
    func doubleTapSavesOnce() async {
        let viewModel = await makeStartedViewModel()
        await viewModel.capture()

        async let first: Void = viewModel.savePendingPhoto(to: .newSeries(name: "Garden"))
        async let second: Void = viewModel.savePendingPhoto(to: .newSeries(name: "Garden"))
        _ = await (first, second)

        #expect(library.photos.photos.count == 1)
        #expect(library.library.series.count == 1)
        #expect(viewModel.pendingPhoto == nil)
    }

    @Test("Discarding does not save anything")
    func discard() async {
        let viewModel = await makeStartedViewModel()
        await viewModel.capture()

        viewModel.discardPendingPhoto()

        #expect(viewModel.pendingPhoto == nil)
        #expect(library.photos.photos.isEmpty)
    }

    @Test("A failing capture shows an error")
    func captureFailure() async {
        camera.captureError = .captureFailed
        let viewModel = await makeStartedViewModel()

        await viewModel.capture()

        #expect(viewModel.errorMessage == CameraError.captureFailed.message)
        #expect(viewModel.pendingPhoto == nil)
    }

    @Test("Starting a new photo of a series restores its zoom and activates it")
    func startNewPhotoInSeries() async {
        let viewModel = await makeStartedViewModel()
        viewModel.selectZoom(viewModel.zoomLevels[2])
        await viewModel.capture()
        await viewModel.savePendingPhoto(to: .newSeries(name: "Tree"))
        guard let series = viewModel.activeSeries else {
            Issue.record("Expected an active series")
            return
        }
        viewModel.endSeries()
        viewModel.selectZoom(viewModel.zoomLevels[0])

        await viewModel.startNewPhoto(in: series)

        #expect(viewModel.activeSeries?.name == "Tree")
        #expect(viewModel.currentZoom.displayFactor == 2)
    }

    @Test("A series restores the exact zoom of its last photo, not just the nearest lens")
    func startNewPhotoRestoresExactZoom() async {
        let viewModel = await makeStartedViewModel()
        viewModel.setZoomFactor(1.5)
        await viewModel.capture()
        await viewModel.savePendingPhoto(to: .newSeries(name: "Bridge"))
        guard let series = viewModel.activeSeries else {
            Issue.record("Expected an active series")
            return
        }
        viewModel.selectZoom(viewModel.zoomLevels[0])

        await viewModel.startNewPhoto(in: series)

        #expect(viewModel.currentZoom.displayFactor == 1.5)
    }
}
