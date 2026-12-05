import SwiftUI

/// All photos of a series in a chronological grid, with actions for the next photo and comparing.
struct SeriesDetailScreen: View {
    @State private var viewModel: SeriesDetailViewModel
    let startNewPhoto: (Series) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isComparing = false
    @State private var selectedPhoto: SeriesPhoto?
    @State private var seriesToDelete: Series?
    @State private var seriesToRename: Series?

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 2)]

    init(viewModel: SeriesDetailViewModel, startNewPhoto: @escaping (Series) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.startNewPhoto = startNewPhoto
    }

    var body: some View {
        ScrollView {
            if !viewModel.series.photoLocations.isEmpty {
                SeriesMapView(locations: viewModel.series.photoLocations)
                    .frame(height: 180)
                    .clipShape(.rect(cornerRadius: 12))
                    .padding(.horizontal)
                    .padding(.bottom, Theme.spacing)
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(viewModel.photos) { photo in
                    Button {
                        selectedPhoto = photo
                    } label: {
                        PhotoCell(photo: photo, library: viewModel.library)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Remove from Series", systemImage: "minus.circle", role: .destructive) {
                            Task { await viewModel.remove(photo) }
                        }
                    }
                }
            }
        }
        .overlay {
            if viewModel.photos.isEmpty {
                ContentUnavailableView(
                    "No Photos",
                    systemImage: "photo.on.rectangle",
                    description: Text("Take the first photo of this series.")
                )
            }
        }
        .navigationTitle(viewModel.series.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("More", systemImage: "ellipsis") {
                    Button("Compare", systemImage: "rectangle.split.2x1") { isComparing = true }
                        .disabled(!viewModel.canCompare)
                    Toggle("Save Location", systemImage: "location", isOn: Binding(
                        get: { viewModel.series.recordsLocation },
                        set: { viewModel.setRecordsLocation($0) }
                    ))
                    Button("Rename", systemImage: "pencil") { seriesToRename = viewModel.series }
                    Button("Delete Series", systemImage: "trash", role: .destructive) { seriesToDelete = viewModel.series }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                Button {
                    startNewPhoto(viewModel.series)
                } label: {
                    Label("New Photo", systemImage: "camera.fill")
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal)
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("newPhotoInSeries")
            }
        }
        .navigationDestination(isPresented: $isComparing) {
            CompareScreen(photos: viewModel.photos, library: viewModel.library)
        }
        .sheet(item: $selectedPhoto) { photo in
            PhotoViewer(photo: photo, library: viewModel.library)
        }
        .seriesDeletionDialog(series: $seriesToDelete) { _, deletingPhotos in
            Task { await viewModel.delete(deletingPhotos: deletingPhotos) }
        }
        .renameSeriesAlert(series: $seriesToRename) { _, name in
            Task { await viewModel.rename(to: name) }
        }
        .errorAlert(message: $viewModel.errorMessage)
        .onChange(of: viewModel.isDeleted) { _, deleted in
            if deleted { dismiss() }
        }
    }
}

/// A grid cell: the photo and its date.
private struct PhotoCell: View {
    let photo: SeriesPhoto
    let library: SeriesLibrary

    var body: some View {
        AssetThumbnail(assetIdentifier: photo.assetIdentifier, library: library)
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay(alignment: .bottomLeading) {
                Text(photo.capturedAt.formatted(date: .numeric, time: .omitted))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
                    .padding(6)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(photo.capturedAt.formatted(date: .long, time: .shortened)))
            .accessibilityAddTraits(.isButton)
    }
}

/// One photo of a series, large, with its date.
struct PhotoViewer: View {
    let photo: SeriesPhoto
    let library: SeriesLibrary
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel(Text(photo.capturedAt.formatted(date: .long, time: .shortened)))
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(photo.capturedAt.formatted(date: .abbreviated, time: .shortened))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .task {
                image = await library.image(for: photo.assetIdentifier, targetSize: CGSize(width: 2400, height: 2400))
            }
        }
    }
}
