@testable import Pentimo

/// A ``CameraService`` whose permission the test controls.
final class CameraServiceStub: CameraService {
    var authorization: CameraAuthorization
    /// What `requestAuthorization()` should switch to.
    var authorizationAfterRequest: CameraAuthorization

    init(authorization: CameraAuthorization, authorizationAfterRequest: CameraAuthorization = .authorized) {
        self.authorization = authorization
        self.authorizationAfterRequest = authorizationAfterRequest
    }

    func requestAuthorization() async -> CameraAuthorization {
        authorization = authorizationAfterRequest
        return authorization
    }
}
