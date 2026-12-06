import MapKit
import SwiftUI

/// A small map with the places where the photos of a series were taken, to find the spot again.
struct SeriesMapView: View {
    let locations: [GeoCoordinate]

    var body: some View {
        Map(initialPosition: initialPosition, interactionModes: [.pan, .zoom]) {
            ForEach(Array(locations.enumerated()), id: \.offset) { index, location in
                Marker(
                    String(localized: "Photo \(index + 1)"),
                    systemImage: "camera.fill",
                    coordinate: CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
                )
                .tint(Color.accentColor)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .overlay(alignment: .topTrailing) {
            if let latest = locations.last {
                Button("Open in Maps", systemImage: "map") { openInMaps(latest) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .padding(8)
            }
        }
        .accessibilityLabel(Text("Map of \(locations.count) photo locations"))
    }

    /// A region around all photo places, at least a few hundred metres wide so streets are visible.
    private var initialPosition: MapCameraPosition {
        guard !locations.isEmpty else { return .automatic }
        let latitudes = locations.map(\.latitude)
        let longitudes = locations.map(\.longitude)
        let center = CLLocationCoordinate2D(
            latitude: (latitudes.min()! + latitudes.max()!) / 2,
            longitude: (longitudes.min()! + longitudes.max()!) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((latitudes.max()! - latitudes.min()!) * 1.5, 0.006),
            longitudeDelta: max((longitudes.max()! - longitudes.min()!) * 1.5, 0.006)
        )
        return .region(MKCoordinateRegion(center: center, span: span))
    }

    private func openInMaps(_ location: GeoCoordinate) {
        let item = MKMapItem(
            location: CLLocation(latitude: location.latitude, longitude: location.longitude),
            address: nil
        )
        item.openInMaps()
    }
}
