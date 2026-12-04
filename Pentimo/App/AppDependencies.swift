import SwiftData

/// The composition root: the single place where concrete service implementations are created.
///
/// View models receive services through their protocols, never by creating them themselves.
/// Tests and SwiftUI previews build their own `AppDependencies` with test doubles instead.
@Observable
final class AppDependencies {
    let cameraService: any CameraService
    let photoLibraryService: any PhotoLibraryService
    let modelContainer: ModelContainer

    init(
        cameraService: any CameraService,
        photoLibraryService: any PhotoLibraryService,
        modelContainer: ModelContainer
    ) {
        self.cameraService = cameraService
        self.photoLibraryService = photoLibraryService
        self.modelContainer = modelContainer
    }

    /// Dependencies backed by the real system frameworks.
    static func live() -> AppDependencies {
        AppDependencies(
            cameraService: SystemCameraService(),
            photoLibraryService: SystemPhotoLibraryService(),
            modelContainer: PersistenceController.makeContainer()
        )
    }
}
