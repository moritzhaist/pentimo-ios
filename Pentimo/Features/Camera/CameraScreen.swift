import SwiftUI

/// The app's start screen: the live camera image with controls, laid out like the system Camera app.
///
/// The screen stays in portrait; when the iPhone is turned, only the icons rotate.
struct CameraScreen: View {
    @State private var viewModel: CameraViewModel
    @State private var orientation = DeviceOrientationObserver()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    init(viewModel: CameraViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                CameraTopBar(viewModel: viewModel, iconRotation: iconRotation)
                Spacer(minLength: 0)
                viewfinder
                Spacer(minLength: 0)
                CameraBottomBar(viewModel: viewModel, iconRotation: iconRotation)
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .task { await viewModel.start() }
        .onAppear {
            OrientationLock.set(.portrait)
            orientation.start()
        }
        .onDisappear { orientation.stop() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: Task { await viewModel.start() }
            case .background: viewModel.stop()
            default: break
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var iconRotation: Angle {
        orientation.orientation.uprightRotation
    }

    private var viewfinder: some View {
        ZStack {
            switch viewModel.status {
            case .running, .starting:
                CameraPreview(cameraService: viewModel.camera) { point in
                    viewModel.showFocus(at: point)
                }
                FocusIndicatorView(indicator: viewModel.focusIndicator)
            case let .unavailable(message, canOpenSettings):
                CameraUnavailableView(message: message, canOpenSettings: canOpenSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        }
        .aspectRatio(Theme.cameraAspectRatio, contentMode: .fit)
        .clipped()
    }
}

/// Shown instead of the live image when the camera cannot be used.
private struct CameraUnavailableView: View {
    let message: String
    let canOpenSettings: Bool
    let openSettings: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Camera Unavailable", systemImage: "camera.fill")
        } description: {
            Text(message)
        } actions: {
            if canOpenSettings {
                Button("Open Settings", action: openSettings)
                    .buttonStyle(.glassProminent)
            }
        }
    }
}

/// A yellow square that briefly marks the focus point, like in the system Camera app.
private struct FocusIndicatorView: View {
    let indicator: FocusIndicator?
    @State private var isVisible = false

    var body: some View {
        GeometryReader { proxy in
            if let indicator, isVisible {
                Rectangle()
                    .strokeBorder(.yellow, lineWidth: 1.5)
                    .frame(width: 72, height: 72)
                    .position(x: indicator.point.x * proxy.size.width, y: indicator.point.y * proxy.size.height)
                    .transition(.scale(scale: 1.4).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: indicator?.id) {
            guard indicator != nil else { return }
            withAnimation(.snappy) { isVisible = true }
            try? await Task.sleep(for: .seconds(1))
            withAnimation(.easeOut) { isVisible = false }
        }
    }
}

#Preview {
    CameraScreen(viewModel: CameraViewModel(
        cameraService: SimulatedCameraService(),
        photoLibraryService: PreviewPhotoLibraryService()
    ))
}
