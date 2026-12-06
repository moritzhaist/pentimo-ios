import SwiftUI

/// Shows the onboarding on first launch, afterwards the camera.
struct RootView: View {
    let dependencies: AppDependencies
    @AppStorage private var hasCompletedOnboarding: Bool

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _hasCompletedOnboarding = AppStorage(wrappedValue: false, OnboardingViewModel.completedKey, store: dependencies.defaults)
    }

    var body: some View {
        Group {
            if hasCompletedOnboarding {
                CameraScreen(viewModel: CameraViewModel(
                    cameraService: dependencies.cameraService,
                    library: dependencies.seriesLibrary,
                    locationService: dependencies.locationService,
                    motionService: dependencies.motionService,
                    defaults: dependencies.defaults
                ))
                .transition(.opacity)
            } else {
                OnboardingScreen(viewModel: OnboardingViewModel(
                    cameraService: dependencies.cameraService,
                    photoLibraryService: dependencies.photoLibraryService,
                    locationService: dependencies.locationService,
                    defaults: dependencies.defaults
                ))
                .transition(.opacity)
            }
        }
        .animation(.easeInOut, value: hasCompletedOnboarding)
    }
}
