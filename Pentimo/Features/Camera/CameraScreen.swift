import SwiftUI

/// The app's start screen. Will host the live camera preview.
///
/// Placeholder: shows the app name and the camera permission state.
struct CameraScreen: View {
    let viewModel: CameraViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.aperture")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Pentimo")
                .font(.largeTitle.bold())
                .accessibilityIdentifier("appTitle")
            Text("Reshoot the same scene, again and again.")
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(viewModel.statusText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .onAppear { viewModel.refresh() }
    }
}

#Preview {
    CameraScreen(viewModel: CameraViewModel(cameraService: PreviewCameraService()))
}

/// Camera service for SwiftUI previews.
private final class PreviewCameraService: CameraService {
    var authorization: CameraAuthorization = .authorized

    func requestAuthorization() async -> CameraAuthorization {
        authorization
    }
}
