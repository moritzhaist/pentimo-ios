import SwiftUI

/// Three short pages on first launch: the idea, the permissions, and off to the camera.
/// Can be skipped at any time.
struct OnboardingScreen: View {
    @State private var viewModel: OnboardingViewModel
    @Environment(\.openURL) private var openURL

    init(viewModel: OnboardingViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if viewModel.page != .start {
                    Button("Skip") { viewModel.complete() }
                        .accessibilityIdentifier("skipOnboarding")
                }
            }
            .padding()
            .frame(minHeight: 56)

            TabView(selection: $viewModel.page) {
                PrinciplePage().tag(OnboardingViewModel.Page.principle)
                PermissionsPage(viewModel: viewModel, openSettings: openSettings).tag(OnboardingViewModel.Page.permissions)
                StartPage().tag(OnboardingViewModel.Page.start)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                withAnimation { viewModel.next() }
            } label: {
                Text(viewModel.page == .start ? "Open Camera" : "Continue")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .padding()
            .accessibilityIdentifier("onboardingNext")
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}

/// Page 1: an earlier photo lies over the live image and is lined up.
private struct PrinciplePage: View {
    @State private var isAligned = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingPage(
            title: "Same Scene, Again and Again",
            text: """
            Pentimo lays an earlier photo over the camera image. \
            Line both up and take the picture – summer and winter, before and after.
            """
        ) {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.tint.opacity(0.25))
                    .overlay(Image(systemName: "tree.fill").font(.system(size: 64)).foregroundStyle(.tint))
                    .frame(width: 150, height: 200)
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(.tint, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .overlay(Image(systemName: "tree").font(.system(size: 64)).foregroundStyle(.tint))
                    .frame(width: 150, height: 200)
                    .offset(x: isAligned ? 0 : 36, y: isAligned ? 0 : -24)
                    .rotationEffect(.degrees(isAligned ? 0 : 6))
            }
            .accessibilityHidden(true)
            .task {
                guard !reduceMotion else {
                    isAligned = true
                    return
                }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1.2))
                    withAnimation(.spring(duration: 1)) { isAligned.toggle() }
                }
            }
        }
    }
}

/// Page 2: why Pentimo needs camera and photos, with buttons to allow them.
private struct PermissionsPage: View {
    let viewModel: OnboardingViewModel
    let openSettings: () -> Void

    var body: some View {
        OnboardingPage(
            title: "Permissions",
            text: "Your photos stay with you. Pentimo uploads nothing and tracks nothing."
        ) {
            VStack(spacing: Theme.spacing) {
                PermissionRow(
                    symbol: "camera.fill",
                    title: "Camera",
                    detail: "To take photos.",
                    state: state(for: viewModel.cameraAuthorization),
                    request: { Task { await viewModel.requestCameraAccess() } },
                    openSettings: openSettings
                )
                PermissionRow(
                    symbol: "photo.on.rectangle",
                    title: "Photos",
                    detail: "To save photos, show earlier ones and keep series in albums.",
                    state: state(for: viewModel.photoAuthorization),
                    request: { Task { await viewModel.requestPhotoAccess() } },
                    openSettings: openSettings
                )
                PermissionRow(
                    symbol: "location.fill",
                    title: "Location (optional)",
                    detail: "To remember where a photo was taken, so you find the spot again.",
                    state: state(for: viewModel.locationAuthorization),
                    request: { Task { await viewModel.requestLocationAccess() } },
                    openSettings: openSettings
                )
            }
        }
    }

    private func state(for authorization: CameraAuthorization) -> PermissionRow.State {
        switch authorization {
        case .notDetermined: .undecided
        case .authorized: .allowed
        case .denied: .denied
        }
    }

    private func state(for authorization: LocationAuthorization) -> PermissionRow.State {
        switch authorization {
        case .notDetermined: .undecided
        case .authorized: .allowed
        case .denied: .denied
        }
    }

    private func state(for authorization: PhotoLibraryAuthorization) -> PermissionRow.State {
        switch authorization {
        case .notDetermined: .undecided
        case .authorized, .limited: .allowed
        case .denied: .denied
        }
    }
}

/// One permission with its reason and an Allow button.
struct PermissionRow: View {
    enum State {
        case undecided, allowed, denied
    }

    let symbol: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let state: State
    let request: () -> Void
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: Theme.spacing) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            switch state {
            case .undecided:
                Button("Allow", action: request)
                    .buttonStyle(.glass)
            case .allowed:
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .accessibilityLabel("Allowed")
            case .denied:
                Button("Settings", action: openSettings)
                    .buttonStyle(.glass)
            }
        }
        .padding()
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

/// Page 3: ready to go.
private struct StartPage: View {
    var body: some View {
        OnboardingPage(
            title: "Ready",
            text: "Choose a reference with the button next to the shutter, or just take your first photo and start a series."
        ) {
            Image(systemName: "camera.aperture")
                .font(.system(size: 96))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
        }
    }
}

/// Common layout of an onboarding page: picture, title and text.
private struct OnboardingPage<Picture: View>: View {
    let title: LocalizedStringKey
    let text: LocalizedStringKey
    @ViewBuilder let picture: Picture

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.spacing * 2) {
                picture
                    .frame(minHeight: 220)
                Text(title)
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Text(text)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.vertical)
            .padding(.bottom, 40)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
