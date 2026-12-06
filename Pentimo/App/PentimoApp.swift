import SwiftData
import SwiftUI

/// The app entry point.
///
/// Builds the dependencies once and hands them to the view hierarchy.
/// After the onboarding on first launch, the app starts directly in the camera, like the system Camera app.
@main
struct PentimoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var dependencies = AppDependencies.forCurrentLaunch()

    var body: some Scene {
        WindowGroup {
            RootView(dependencies: dependencies)
        }
        .modelContainer(dependencies.modelContainer)
    }
}
