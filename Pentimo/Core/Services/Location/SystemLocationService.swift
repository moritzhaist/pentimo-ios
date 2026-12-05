import CoreLocation

/// ``LocationService`` backed by Core Location.
final class SystemLocationService: NSObject, LocationService, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    /// Everyone waiting for the user's answer; two requests at once must both get it.
    private var authorizationContinuations: [CheckedContinuation<LocationAuthorization, Never>] = []

    /// How long to wait for a location fix before giving up.
    private static let timeout: Duration = .seconds(6)

    override init() {
        super.init()
        manager.delegate = self
    }

    var authorization: LocationAuthorization {
        Self.map(manager.authorizationStatus)
    }

    func requestAuthorization() async -> LocationAuthorization {
        guard authorization == .notDetermined else { return authorization }
        return await withCheckedContinuation { continuation in
            authorizationContinuations.append(continuation)
            if authorizationContinuations.count == 1 {
                manager.requestWhenInUseAuthorization()
            }
        }
    }

    func currentLocation() async -> GeoCoordinate? {
        guard authorization == .authorized else { return nil }
        return await withTaskGroup(of: GeoCoordinate?.self) { group in
            group.addTask { await Self.firstAccurateLocation() }
            group.addTask {
                try? await Task.sleep(for: Self.timeout)
                return nil
            }
            // Whichever finishes first wins: a location, or the timeout's nil.
            let first = await group.next()
            group.cancelAll()
            return first.flatMap { $0 }
        }
    }

    /// The first location update that is accurate enough to find the spot again.
    @concurrent
    nonisolated private static func firstAccurateLocation() async -> GeoCoordinate? {
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                guard let location = update.location else { continue }
                if location.horizontalAccuracy >= 0, location.horizontalAccuracy < 100 {
                    return GeoCoordinate(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
                }
            }
        } catch {
            return nil
        }
        return nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = Self.map(manager.authorizationStatus)
        Task { @MainActor in
            guard status != .notDetermined else { return }
            let waiting = self.authorizationContinuations
            self.authorizationContinuations = []
            for continuation in waiting {
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func map(_ status: CLAuthorizationStatus) -> LocationAuthorization {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways: .authorized
        case .notDetermined: .notDetermined
        case .denied, .restricted: .denied
        @unknown default: .denied
        }
    }
}
