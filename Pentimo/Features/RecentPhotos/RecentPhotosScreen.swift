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
                SeriesPicker(library: viewModel.library) { destination in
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
        TabView(selection: $viewModel.selection) {
            ForEach(viewModel.photos) { photo in
                RecentPhotoPage(photo: photo, library: viewModel.library)
                    .accessibilityIdentifier("recentPhoto")
                    .tag(Optional(photo.id))
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(.black)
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
                    Label {
                        Text("In “\(names.formatted(.list(type: .and)))”")
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .accessibilityIdentifier("addRecentToSeries")
    }
}

/// One photo, loaded at screen size.
private struct RecentPhotoPage: View {
    let photo: RecentPhoto
    let library: SeriesLibrary
    @State private var image: UIImage?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel(Text("Photo from \(photo.capturedAt, format: .dateTime.day().month().hour().minute())"))
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: photo.id) {
            let side = 1200 * displayScale
            image = await library.image(for: photo.assetIdentifier, targetSize: CGSize(width: side, height: side))
        }
    }
}
