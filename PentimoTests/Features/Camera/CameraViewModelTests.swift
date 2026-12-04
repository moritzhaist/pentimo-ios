@testable import Pentimo
import Testing

@Suite("CameraViewModel")
struct CameraViewModelTests {
    @Test("Reads the permission from the service on creation")
    func readsInitialAuthorization() {
        let viewModel = CameraViewModel(cameraService: CameraServiceStub(authorization: .denied))

        #expect(viewModel.authorization == .denied)
    }

    @Test("Refresh picks up a permission change")
    func refreshUpdatesAuthorization() {
        let service = CameraServiceStub(authorization: .notDetermined)
        let viewModel = CameraViewModel(cameraService: service)

        service.authorization = .authorized
        viewModel.refresh()

        #expect(viewModel.authorization == .authorized)
    }

    @Test("Every permission has its own status text", arguments: [
        CameraAuthorization.notDetermined, .authorized, .denied
    ])
    func statusTextIsNotEmpty(authorization: CameraAuthorization) {
        let viewModel = CameraViewModel(cameraService: CameraServiceStub(authorization: authorization))

        #expect(!viewModel.statusText.isEmpty)
    }
}
