import SwiftData
import SwiftUI

/// The app entry point.
///
/// Builds the live dependencies once and hands them to the view hierarchy.
/// The app starts directly in the camera, like the system Camera app.
@main
struct PentimoApp: App {
    @State private var dependencies = AppDependencies.live()

    var body: some Scene {
        WindowGroup {
            CameraScreen(viewModel: CameraViewModel(cameraService: dependencies.cameraService))
        }
        .modelContainer(dependencies.modelContainer)
    }
}
