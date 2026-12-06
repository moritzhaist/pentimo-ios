import Foundation

/// State and actions of the onboarding shown on first launch.
@Observable
final class OnboardingViewModel {
    /// The pages, in order.
    enum Page: Int, CaseIterable, Hashable {
        case principle
        case permissions
        case start
    }

    private let cameraService: any CameraService
    private let photoLibraryService: any PhotoLibraryService
    private let locationService: any LocationService
    private let defaults: UserDefaults

    var page: Page = .principle
    private(set) var cameraAuthorization: CameraAuthorization
    private(set) var photoAuthorization: PhotoLibraryAuthorization
    private(set) var locationAuthorization: LocationAuthorization

    init(
        cameraService: any CameraService,
        photoLibraryService: any PhotoLibraryService,
        locationService: any LocationService,
        defaults: UserDefaults
    ) {
        self.cameraService = cameraService
        self.photoLibraryService = photoLibraryService
        self.locationService = locationService
        self.defaults = defaults
        cameraAuthorization = cameraService.authorization
        photoAuthorization = photoLibraryService.authorization
        locationAuthorization = locationService.authorization
    }

    /// Whether onboarding was finished or skipped before.
    static func isCompleted(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: completedKey)
    }

    /// Goes to the next page, or finishes on the last one.
    func next() {
        if let following = Page(rawValue: page.rawValue + 1) {
            page = following
        } else {
            complete()
        }
    }

    func requestCameraAccess() async {
        cameraAuthorization = await cameraService.requestAuthorization()
    }

    func requestPhotoAccess() async {
        photoAuthorization = await photoLibraryService.requestAuthorization()
    }

    func requestLocationAccess() async {
        locationAuthorization = await locationService.requestAuthorization()
    }

    /// Marks onboarding as done; it is not shown again.
    func complete() {
        defaults.set(true, forKey: Self.completedKey)
    }

    /// The defaults key, also observed by the root view.
    static let completedKey = "hasCompletedOnboarding"
}
