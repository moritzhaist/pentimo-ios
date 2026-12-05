import MapKit
import SwiftUI

/// When, where and how a photo was taken, laid out like the info panel of the Photos app.
struct PhotoInfoPanel<Item: PhotoItem>: View {
    let item: Item
    let library: SeriesLibrary
    @State private var metadata: PhotoMetadata?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.capturedAt, format: .dateTime.weekday(.wide).day().month(.wide).year().hour().minute())
                .font(.subheadline.weight(.semibold))
            VStack(alignment: .leading, spacing: 4) {
                if let camera = metadata?.cameraModel {
                    Text(camera)
                        .font(.footnote.weight(.semibold))
                }
                if let lens = lensDescription {
                    Text(lens)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let file = fileDescription {
                    Text(file)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if !exposureValues.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(exposureValues.enumerated()), id: \.offset) { index, value in
                        if index > 0 {
                            Divider().frame(height: 14)
                        }
                        Text(value)
                            .font(.caption.monospacedDigit())
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 6)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 8))
            }
            if !seriesNames.isEmpty {
                Label {
                    Text(seriesNames.formatted(.list(type: .and)))
                } icon: {
                    Image(systemName: "square.stack.3d.up")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("In series: \(seriesNames.formatted(.list(type: .and)))"))
            }
            if let location = item.location {
                SmallPhotoMap(location: location)
                    .frame(height: 90)
                    .clipShape(.rect(cornerRadius: 10))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .task(id: item.assetIdentifier) {
            metadata = await library.metadata(for: item.assetIdentifier)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("photoInfo")
    }

    /// The series the photo belongs to; a photo can be in several.
    private var seriesNames: [String] {
        library.series(containing: item.assetIdentifier).map(\.name)
    }

    /// For example "iPhone 17 Pro back triple camera 6.765mm f/1.78 · Zoom 2× · 48 mm".
    private var lensDescription: String? {
        var parts: [String] = []
        if let lens = metadata?.lensModel {
            parts.append(lens)
        }
        if let zoom = item.zoomFactor {
            parts.append(String(localized: "Zoom \(ZoomLevel(displayFactor: zoom, deviceFactor: 1).label)×"))
        }
        if let focal = metadata?.focalLength35mm {
            parts.append(String(localized: "\(focal) mm (35 mm equivalent)"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// For example "12 MP · 3024 × 4032 · 2.1 MB · HEIF".
    private var fileDescription: String? {
        guard let metadata else { return nil }
        var parts: [String] = []
        if let megapixels = metadata.megapixels {
            parts.append(String(localized: "\(megapixels) MP"))
        }
        if let width = metadata.pixelWidth, let height = metadata.pixelHeight {
            parts.append("\(width) × \(height)")
        }
        if let size = metadata.fileSize {
            parts.append(Int64(size).formatted(.byteCount(style: .file)))
        }
        if let format = metadata.format {
            parts.append(format)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// ISO, focal length, exposure bias, aperture and shutter speed, as in the Photos app.
    private var exposureValues: [String] {
        guard let metadata else { return [] }
        var values: [String] = []
        if let iso = metadata.iso {
            values.append("ISO \(iso)")
        }
        if let focal = metadata.focalLength {
            values.append("\(focal.formatted(.number.precision(.fractionLength(0...2)))) mm")
        }
        if let bias = metadata.exposureBias {
            values.append("\(bias.formatted(.number.precision(.fractionLength(0...1)))) ev")
        }
        if let aperture = metadata.aperture {
            values.append("ƒ\(aperture.formatted(.number.precision(.fractionLength(0...2))))")
        }
        if let time = metadata.exposureTime, let speed = PhotoMetadata.shutterSpeed(time) {
            values.append(speed)
        }
        return values
    }
}

/// A small, fixed map with the place of one photo.
private struct SmallPhotoMap: View {
    let location: GeoCoordinate

    var body: some View {
        let coordinate = CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
        Map(initialPosition: .camera(MapCamera(centerCoordinate: coordinate, distance: 1500)), interactionModes: []) {
            Marker("", systemImage: "camera.fill", coordinate: coordinate)
                .tint(Color.accentColor)
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .accessibilityLabel("Map of where the photo was taken")
    }
}
