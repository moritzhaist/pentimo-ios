import Foundation
import SwiftData

/// The composition root: the single place where concrete service implementations are created.
///
/// View models receive services through their protocols, never by creating them themselves.
/// Tests and SwiftUI previews build their own `AppDependencies` with test doubles instead.
@Observable
final class AppDependencies {
    let cameraService: any CameraService
    let photoLibraryService: any PhotoLibraryService
    let locationService: any LocationService
    let motionService: any MotionService
    let modelContainer: ModelContainer
    let defaults: UserDefaults
    let seriesLibrary: SeriesLibrary

    init(
        cameraService: any CameraService,
        photoLibraryService: any PhotoLibraryService,
        locationService: any LocationService,
        motionService: any MotionService,
        modelContainer: ModelContainer,
        defaults: UserDefaults
    ) {
        self.cameraService = cameraService
        self.photoLibraryService = photoLibraryService
        self.locationService = locationService
        self.motionService = motionService
        self.modelContainer = modelContainer
        self.defaults = defaults
        self.seriesLibrary = SeriesLibrary(
            store: SwiftDataSeriesStore(context: modelContainer.mainContext),
            photoLibrary: photoLibraryService,
            defaults: defaults
        )
        seriesLibrary.startWatchingPhotoLibrary()
    }

    /// Dependencies for the current launch: in-memory doubles for UI tests,
    /// otherwise the real system frameworks.
    static func forCurrentLaunch() -> AppDependencies {
        LaunchArguments.isUITesting ? uiTesting() : live()
    }

    /// Dependencies backed by the real system frameworks.
    /// On the Simulator, which has no camera, a simulated camera is used.
    static func live() -> AppDependencies {
        #if targetEnvironment(simulator)
        let camera: any CameraService = SimulatedCameraService()
        let motion: any MotionService = FixedMotionService()
        #else
        let camera: any CameraService = SystemCameraService()
        let motion: any MotionService = SystemMotionService()
        #endif
        return AppDependencies(
            cameraService: camera,
            photoLibraryService: SystemPhotoLibraryService(),
            locationService: SystemLocationService(),
            motionService: motion,
            modelContainer: PersistenceController.makeContainer(),
            defaults: .standard
        )
    }

    /// Dependencies for UI tests: nothing touches real data or asks for permissions.
    static func uiTesting() -> AppDependencies {
        let defaults = UserDefaults(suiteName: "PentimoUITests") ?? .standard
        defaults.removePersistentDomain(forName: "PentimoUITests")
        if !LaunchArguments.showsOnboarding {
            defaults.set(true, forKey: OnboardingViewModel.completedKey)
        }
        return AppDependencies(
            cameraService: SimulatedCameraService(),
            photoLibraryService: InMemoryPhotoLibraryService(),
            locationService: FixedLocationService(),
            motionService: FixedMotionService(),
            modelContainer: PersistenceController.makeContainer(inMemory: true),
            defaults: defaults
        )
    }
}

/// Launch arguments the app understands.
enum LaunchArguments {
    /// Passed by the UI tests to run the app with in-memory doubles.
    static let uiTesting = "-uiTesting"

    /// Passed by UI tests that test the onboarding itself.
    static let showOnboarding = "-showOnboarding"

    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains(uiTesting)
    }

    static var showsOnboarding: Bool {
        ProcessInfo.processInfo.arguments.contains(showOnboarding)
    }
}
