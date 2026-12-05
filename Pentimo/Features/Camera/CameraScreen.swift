import PhotosUI
import SwiftUI

/// The app's start screen: the live camera image with controls, laid out like the system Camera app.
///
/// The screen stays in portrait; when the iPhone is turned, only the icons rotate.
struct CameraScreen: View {
    @State private var viewModel: CameraViewModel
    @State private var orientation = DeviceOrientationObserver()
    @State private var isPickingReference = false
    @State private var pickedReference: PhotosPickerItem?
    @State private var isShowingSeries = false
    @State private var isShowingRecentPhotos = false
    @State private var isPickingSeriesReference = false
    /// The zoom when the current pinch began.
    @State private var pinchStartFactor: Double?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    init(viewModel: CameraViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                CameraTopBar(viewModel: viewModel, iconRotation: iconRotation) { isShowingSeries = true }
                Spacer(minLength: 0)
                viewfinder
                Spacer(minLength: 0)
                CameraBottomBar(
                    viewModel: viewModel,
                    iconRotation: iconRotation,
                    pickReference: { isPickingReference = true },
                    pickSeriesReference: { isPickingSeriesReference = true },
                    onThumbnailTap: { isShowingRecentPhotos = true }
                )
            }
        }
        // The camera is always dark, like the system Camera app; sheets follow the system appearance.
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .task { await viewModel.start() }
        .onAppear {
            OrientationLock.set(.portrait)
            orientation.start()
        }
        .onDisappear { orientation.stop() }
        .task(id: orientation.orientation) { await viewModel.updateHolding(orientation.orientation) }
        .sheet(item: Binding(get: { viewModel.pendingPhoto }, set: { if $0 == nil { viewModel.discardPendingPhoto() } })) { pending in
            CaptureReviewSheet(pending: pending, viewModel: viewModel)
        }
        .sheet(isPresented: $isShowingSeries, onDismiss: seriesDidClose) {
            SeriesListScreen(viewModel: SeriesListViewModel(library: viewModel.seriesLibrary)) { series in
                isShowingSeries = false
                Task { await viewModel.startNewPhoto(in: series) }
            }
            .onAppear { OrientationLock.set(.allButUpsideDown) }
        }
        .sheet(isPresented: $isPickingSeriesReference, onDismiss: seriesDidClose) {
            SeriesReferencePicker(library: viewModel.seriesLibrary) { series in
                isPickingSeriesReference = false
                Task { await viewModel.startNewPhoto(in: series) }
            }
            .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $isShowingRecentPhotos, onDismiss: seriesDidClose) {
            RecentPhotosScreen(viewModel: RecentPhotosViewModel(library: viewModel.seriesLibrary)) { photo in
                isShowingRecentPhotos = false
                Task { await viewModel.useReference(assetIdentifier: photo.assetIdentifier) }
            }
            .onAppear { OrientationLock.set(.allButUpsideDown) }
        }
        .photosPicker(isPresented: $isPickingReference, selection: $pickedReference, matching: .images, photoLibrary: .shared())
        .onChange(of: pickedReference) { _, item in
            guard let item else { return }
            pickedReference = nil
            Task { await viewModel.useReference(from: item) }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // Photos may have been deleted in the Photos app meanwhile.
                viewModel.seriesLibrary.startWatchingPhotoLibrary()
                Task { await viewModel.start() }
            case .background: viewModel.stop()
            default: break
            }
        }
        .errorAlert(message: $viewModel.errorMessage)
        .removedPhotosNotice(library: viewModel.seriesLibrary)
        // Photos deleted in the Photos app leave the recent photos; the thumbnail moves to the next one.
        .task(id: viewModel.seriesLibrary.recentPhotos.first?.id) { await viewModel.refreshLastPhotoThumbnail() }
    }

    private func seriesDidClose() {
        OrientationLock.set(.portrait)
        viewModel.refreshActiveSeries()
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
                if let image = viewModel.overlayImage, let placement = viewModel.overlayPlacement(holding: orientation.orientation) {
                    ReferenceOverlayView(
                        image: image,
                        style: viewModel.overlayStyle,
                        opacity: viewModel.effectiveOverlayOpacity,
                        placement: placement
                    )
                    .animation(.easeInOut(duration: 0.2), value: viewModel.effectiveOverlayOpacity)
                }
                if viewModel.isGridVisible {
                    ThirdsGrid()
                        .transition(.opacity)
                }
                // A separate view, so the 30 motion updates per second redraw only the level.
                LevelLayer(viewModel: viewModel, iconRotation: iconRotation)
                FocusIndicatorView(indicator: viewModel.focusIndicator)
                overlayStatus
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
        .simultaneousGesture(pinchToZoom)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isGridVisible)
    }

    private var pinchToZoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinchStartFactor == nil {
                    pinchStartFactor = viewModel.currentZoom.displayFactor
                    viewModel.beginZoomAdjustment()
                }
                if let start = pinchStartFactor {
                    viewModel.setZoomFactor(start * value.magnification)
                }
            }
            .onEnded { _ in
                pinchStartFactor = nil
                viewModel.endZoomAdjustment()
            }
    }

    /// A hint about the reference (wrong orientation, aspect ratio) or a progress indicator.
    @ViewBuilder private var overlayStatus: some View {
        let hint = viewModel.overlayPlacement(holding: orientation.orientation)?.hint
        VStack {
            if viewModel.isPreparingEdges {
                ProgressView()
                    .padding(10)
                    .glassEffect(.regular, in: .circle)
            } else if let hint {
                Text(hint.message)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: .capsule)
                    .rotationEffect(iconRotation)
            } else if let guidance = viewModel.alignmentGuidance {
                AlignmentGuideView(guidance: guidance, iconRotation: iconRotation)
                    .transition(.opacity)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .trailing) {
            if viewModel.reference != nil {
                ReferenceTools(viewModel: viewModel, iconRotation: iconRotation)
                    .padding(.trailing, Theme.spacing)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .padding(.vertical, Theme.spacing)
        .animation(.snappy, value: hint)
        .animation(.snappy, value: viewModel.alignmentGuidance == nil)
        .animation(.snappy, value: viewModel.reference?.id)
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

/// The level in the middle of the camera image, when there is something to compare with.
private struct LevelLayer: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle

    var body: some View {
        ZStack {
            if let deviation = viewModel.attitudeDeviation {
                LevelIndicator(deviation: deviation, iconRotation: iconRotation)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.attitudeDeviation == nil)
    }
}

/// Two horizontal and two vertical lines that divide the image into thirds, for lining up a shot.
private struct ThirdsGrid: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            for fraction in [1.0 / 3, 2.0 / 3] {
                lines.move(to: CGPoint(x: size.width * fraction, y: 0))
                lines.addLine(to: CGPoint(x: size.width * fraction, y: size.height))
                lines.move(to: CGPoint(x: 0, y: size.height * fraction))
                lines.addLine(to: CGPoint(x: size.width, y: size.height * fraction))
            }
            context.stroke(lines, with: .color(.white.opacity(0.45)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
    let dependencies = AppDependencies.uiTesting()
    CameraScreen(viewModel: CameraViewModel(
        cameraService: dependencies.cameraService,
        library: dependencies.seriesLibrary,
        locationService: dependencies.locationService
    ))
}
