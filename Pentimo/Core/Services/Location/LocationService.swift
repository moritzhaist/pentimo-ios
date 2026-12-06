/// Whether the app may read the location while it is in use.
enum LocationAuthorization: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

/// Access to the current location, used to remember where a photo was taken.
///
/// The location is read only when a photo is taken; there is no background tracking.
protocol LocationService: AnyObject {
    var authorization: LocationAuthorization { get }

    /// Asks for "while using the app" access if not decided yet.
    func requestAuthorization() async -> LocationAuthorization

    /// The current location, or `nil` if it is not allowed or not found within a few seconds.
    func currentLocation() async -> GeoCoordinate?
}

/// A ``LocationService`` that always reports the same place; for previews and UI tests.
final class FixedLocationService: LocationService {
    var authorization: LocationAuthorization = .authorized
    var coordinate: GeoCoordinate? = GeoCoordinate(latitude: 48.137, longitude: 11.575)

    func requestAuthorization() async -> LocationAuthorization {
        authorization
    }

    func currentLocation() async -> GeoCoordinate? {
        authorization == .authorized ? coordinate : nil
    }
}
