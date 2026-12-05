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
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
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
    }

    private var pages: some View {
        TabView(selection: $viewModel.selection) {
            ForEach(viewModel.photos) { photo in
                RecentPhotoPage(photo: photo, library: viewModel.library)
                    .tag(Optional(photo.id))
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(.black)
    }

    private var title: Text {
        guard let photo = viewModel.selectedPhoto else { return Text("Photos") }
        return Text(photo.capturedAt, format: .dateTime.day().month().year().hour().minute())
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done", systemImage: "checkmark") { dismiss() }
                .accessibilityIdentifier("closeRecentPhotos")
        }
        if let photo = viewModel.selectedPhoto {
            ToolbarItem(placement: .bottomBar) {
                Button("Use as Reference", systemImage: "square.2.layers.3d") {
                    useAsReference(photo)
                }
                .accessibilityIdentifier("useAsReference")
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                seriesButton
            }
        }
    }

    /// Adds the photo to a series, or names the series it is already in.
    @ViewBuilder private var seriesButton: some View {
        let names = viewModel.seriesNames
        Button {
            isChoosingSeries = true
        } label: {
            if names.isEmpty {
                Label("Add to Series", systemImage: "square.stack.3d.up")
                    .labelStyle(.titleAndIcon)
            } else {
                Label {
                    Text("In “\(names.formatted(.list(type: .and)))”")
                        .lineLimit(1)
                } icon: {
                    Image(systemName: "square.stack.3d.up.fill")
                }
                .labelStyle(.titleAndIcon)
            }
        }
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
