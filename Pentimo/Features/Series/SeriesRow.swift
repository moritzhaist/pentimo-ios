import SwiftUI

/// One series in a list: cover photo, name, number of photos and date of the last photo.
struct SeriesRow: View {
    let series: Series
    let library: SeriesLibrary

    var body: some View {
        HStack(spacing: Theme.spacing) {
            AssetThumbnail(assetIdentifier: series.latestPhoto?.assetIdentifier, library: library)
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(series.name)
                    .font(.headline)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let count = String(localized: "\(series.photoCount) photos")
        guard let latest = series.latestPhoto else { return count }
        return "\(count) · \(latest.capturedAt.formatted(date: .abbreviated, time: .omitted))"
    }
}

/// A square thumbnail of a photo from the library; shows a placeholder while loading or if missing.
struct AssetThumbnail: View {
    let assetIdentifier: String?
    let library: SeriesLibrary
    var pixelSize: CGFloat = 300
    @State private var image: UIImage?
    @State private var isMissing = false

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else if isMissing {
                    Image(systemName: "photo.badge.exclamationmark")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Photo no longer in library")
                } else if assetIdentifier == nil {
                    Image(systemName: "square.stack.3d.up")
                        .foregroundStyle(.secondary)
                }
            }
            .clipped()
            .task(id: assetIdentifier) {
                guard let assetIdentifier else { return }
                image = await library.image(for: assetIdentifier, targetSize: CGSize(width: pixelSize, height: pixelSize))
                isMissing = image == nil
            }
    }
}
