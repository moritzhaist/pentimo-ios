import SwiftUI

/// The photos taken with Pentimo, opened from the thumbnail next to the shutter, like the system
/// Camera app opens the last photo. Swipe right for older photos.
///
/// A photo can be added to a series afterwards or used as the reference for the next shot.
struct RecentPhotosScreen: View {
    @State private var viewModel: RecentPhotosViewModel
    /// Called with a photo the user wants to line up the next shot with.
    let useAsReference: (RecentPhoto) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isChoosingSeries = false
    @State private var showsInfo = false

    init(viewModel: RecentPhotosViewModel, useAsReference: @escaping (RecentPhoto) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.useAsReference = useAsReference
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.photos.isEmpty {
                    ContentUnavailableView(
                        "No Photos",
                        systemImage: "photo",
                        description: Text("Photos you take with Pentimo appear here.")
                    )
                } else {
                    pages
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .safeAreaInset(edge: .bottom) { actions }
            .navigationDestination(isPresented: $isChoosingSeries) {
                SeriesPicker(library: viewModel.library, assetIdentifier: viewModel.selection) { destination in
                    Task {
                        if await viewModel.addSelectedPhoto(to: destination) {
                            isChoosingSeries = false
                        }
                    }
                }
            }
            .errorAlert(message: $viewModel.errorMessage)
        }
        // Photos are viewed on black, like in the Photos app.
        .environment(\.colorScheme, .dark)
    }

    private var pages: some View {
        PhotoPager(items: viewModel.photos, selection: $viewModel.selection, library: viewModel.library, showsInfo: showsInfo)
    }

    /// Date and time of the photo on screen, like the title in the Photos app.
    @ViewBuilder private var title: some View {
        if let photo = viewModel.selectedPhoto {
            VStack(spacing: 0) {
                Text(photo.capturedAt, format: .dateTime.day().month(.wide).year())
                    .font(.headline)
                Text(photo.capturedAt, format: .dateTime.hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("Photos")
                .font(.headline)
        }
    }

    /// The actions for the photo on screen, spelled out so they are easy to tell apart.
    @ViewBuilder private var actions: some View {
        if let photo = viewModel.selectedPhoto {
            HStack(spacing: Theme.spacing) {
                Button {
                    useAsReference(photo)
                } label: {
                    Label("Use as Reference", systemImage: "square.2.layers.3d")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier("useAsReference")
                seriesButton
            }
            .controlSize(.large)
            .lineLimit(1)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            title
        }
        ToolbarItem(placement: .topBarLeading) {
            PhotoInfoButton(showsInfo: $showsInfo)
                .disabled(viewModel.photos.isEmpty)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Done", systemImage: "checkmark") { dismiss() }
                .accessibilityIdentifier("closeRecentPhotos")
        }
    }

    /// Adds the photo to a series, or names the series it is already in.
    @ViewBuilder private var seriesButton: some View {
        let names = viewModel.seriesNames
        Button {
            isChoosingSeries = true
        } label: {
            Group {
                if names.isEmpty {
                    Label("Add to Series", systemImage: "square.stack.3d.up")
                } else {
                    // Tapping adds the photo to another series as well.
                    Label {
                        if names.count == 1, let name = names.first {
                            Text("In “\(name)”")
                        } else {
                            Text("In \(names.count) Series")
                        }
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .accessibilityHint("Adds the photo to another series too.")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .accessibilityIdentifier("addRecentToSeries")
    }
}
