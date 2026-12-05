import Foundation
@testable import Pentimo
import Testing

@Suite("OnboardingViewModel")
struct OnboardingViewModelTests {
    private let camera = CameraServiceStub(authorization: .notDetermined, authorizationAfterRequest: .authorized)
    private let photos = InMemoryPhotoLibraryService()
    private let defaults = UserDefaults(suiteName: "OnboardingViewModelTests-\(UUID().uuidString)")!

    private func makeViewModel() -> OnboardingViewModel {
        OnboardingViewModel(cameraService: camera, photoLibraryService: photos, locationService: FixedLocationService(), defaults: defaults)
    }

    @Test("Continue walks through the pages and completes on the last one")
    func walkThrough() {
        let viewModel = makeViewModel()

        viewModel.next()
        #expect(viewModel.page == .permissions)
        viewModel.next()
        #expect(viewModel.page == .start)
        #expect(!OnboardingViewModel.isCompleted(in: defaults))
        viewModel.next()
        #expect(OnboardingViewModel.isCompleted(in: defaults))
    }

    @Test("Skipping completes immediately")
    func skip() {
        makeViewModel().complete()

        #expect(OnboardingViewModel.isCompleted(in: defaults))
    }

    @Test("Requesting camera access updates the state")
    func cameraAccess() async {
        let viewModel = makeViewModel()
        #expect(viewModel.cameraAuthorization == .notDetermined)

        await viewModel.requestCameraAccess()

        #expect(viewModel.cameraAuthorization == .authorized)
    }
}
