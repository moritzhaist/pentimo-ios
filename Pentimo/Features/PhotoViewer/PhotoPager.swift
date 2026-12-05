import SwiftUI

/// Photos shown one at a time; swipe sideways to move between them, like in the Photos app.
///
/// With `showsInfo` an info panel at the bottom shows when, where and how each photo was taken.
struct PhotoPager<Item: PhotoItem>: View {
    let items: [Item]
    /// The asset identifier of the photo on screen.
    @Binding var selection: String?
    let library: SeriesLibrary
    let showsInfo: Bool

    var body: some View {
        TabView(selection: $selection) {
            ForEach(items, id: \.assetIdentifier) { item in
                PhotoPage(item: item, library: library, showsInfo: showsInfo)
                    .tag(Optional(item.assetIdentifier))
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(.black)
        .animation(.snappy, value: showsInfo)
    }
}

/// One photo, loaded at screen size, with its info panel when asked for.
private struct PhotoPage<Item: PhotoItem>: View {
    let item: Item
    let library: SeriesLibrary
    let showsInfo: Bool
    @State private var image: UIImage?
    /// Set when the photo could not be loaded, for example because it was deleted in the Photos app.
    @State private var isMissing = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel(Text("Photo from \(item.capturedAt, format: .dateTime.day().month().hour().minute())"))
                } else if isMissing {
                    ContentUnavailableView(
                        "Photo Not Available",
                        systemImage: "photo.badge.exclamationmark",
                        description: Text("This photo is no longer in your photo library.")
                    )
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if showsInfo {
                PhotoInfoPanel(item: item, library: library)
                    .padding(.horizontal)
                    .padding(.bottom, Theme.spacing)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .task(id: item.assetIdentifier) {
            let side = Self.pixelSize(displayScale: displayScale)
            image = await library.image(for: item.assetIdentifier, targetSize: CGSize(width: side, height: side))
            isMissing = image == nil
        }
    }
}

extension PhotoPage {
    /// The longest side, in pixels, a photo is loaded at: sharp on screen, yet small enough that the
    /// pager, which keeps the neighbouring pages in memory too, stays light (about 12 MB per page).
    static func pixelSize(displayScale: CGFloat) -> CGFloat {
        min(1200 * displayScale, 2048)
    }
}

/// Shows or hides the info panel of the photo viewer.
struct PhotoInfoButton: View {
    @Binding var showsInfo: Bool

    var body: some View {
        Button {
            showsInfo.toggle()
        } label: {
            Label("Info", systemImage: showsInfo ? "info.circle.fill" : "info.circle")
        }
        .accessibilityValue(showsInfo ? Text("On") : Text("Off"))
        .accessibilityIdentifier("photoInfoButton")
    }
}

/// The photos of a series, opened from its grid; swipe for the other photos.
struct SeriesPhotoViewer: View {
    let photos: [SeriesPhoto]
    let library: SeriesLibrary
    @State private var selection: String?
    @State private var showsInfo = false
    @Environment(\.dismiss) private var dismiss

    init(photos: [SeriesPhoto], startingAt photo: SeriesPhoto, library: SeriesLibrary) {
        self.photos = photos
        self.library = library
        _selection = State(initialValue: photo.assetIdentifier)
    }

    var body: some View {
        NavigationStack {
            PhotoPager(items: photos, selection: $selection, library: library, showsInfo: showsInfo)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        title
                    }
                    ToolbarItem(placement: .topBarLeading) {
                        PhotoInfoButton(showsInfo: $showsInfo)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") { dismiss() }
                            .accessibilityIdentifier("closePhotoViewer")
                    }
                }
        }
        // Photos are viewed on black, like in the Photos app.
        .environment(\.colorScheme, .dark)
    }

    /// "3 of 7" under the date, so it is clear where in the series the photo is.
    @ViewBuilder private var title: some View {
        if let index = photos.firstIndex(where: { $0.assetIdentifier == selection }) {
            VStack(spacing: 0) {
                Text(photos[index].capturedAt, format: .dateTime.day().month(.wide).year())
                    .font(.headline)
                Text("\(index + 1) of \(photos.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
