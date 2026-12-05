import Foundation
import UIKit

/// Where a new photo goes.
enum PhotoDestination {
    /// Only into the photo library.
    case libraryOnly
    /// Into the photo library and an existing series (and its album).
    case series(Series)
    /// Into the photo library and a new series with this name.
    case newSeries(name: String)
}

/// Something went wrong while changing photos or series; carries the message for the user.
struct SeriesLibraryError: Error, Equatable {
    let message: String
    /// The user cancelled on purpose (for example declined deleting photos); no message is shown.
    let isCancellation: Bool

    init(_ error: PhotoLibraryError) {
        message = error.message
        isCancellation = error == .cancelled
    }

    init(_ error: StorageError) {
        message = error.message
        isCancellation = false
    }

    /// The message to show, or `nil` if the user cancelled.
    var alertMessage: String? {
        isCancellation ? nil : message
    }
}

/// Keeps series, their albums in the photo library and Pentimo's metadata in step.
///
/// This is the one place that knows that a series has an album, that a photo is saved to the
/// library before it is added to a series, and so on. Screens use it instead of talking to the
/// photo library and the store separately.
@Observable
final class SeriesLibrary {
    private let store: any SeriesStore
    private let photoLibrary: any PhotoLibraryService
    private let defaults: UserDefaults

    /// All series, most recently used first.
    private(set) var series: [Series] = []

    /// Photos taken with Pentimo, newest first, kept across launches.
    private(set) var recentPhotos: [RecentPhoto] {
        didSet { defaults.set(try? JSONEncoder().encode(recentPhotos), forKey: Self.recentPhotosKey) }
    }

    /// The asset identifier of the last photo taken with Pentimo.
    var lastPhotoIdentifier: String? {
        recentPhotos.first?.assetIdentifier
    }

    init(store: any SeriesStore, photoLibrary: any PhotoLibraryService, defaults: UserDefaults) {
        self.store = store
        self.photoLibrary = photoLibrary
        self.defaults = defaults
        recentPhotos = Self.loadRecentPhotos(from: defaults)
        reload()
    }

    /// Reads the series from the store again.
    func reload() {
        series = store.allSeries()
    }

    // MARK: - Photos

    /// Saves a photo to the photo library and, if requested, adds it to a series.
    /// - Returns: The series the photo was added to, if any.
    @discardableResult
    func save(
        _ photo: CapturedPhoto,
        to destination: PhotoDestination,
        location: GeoCoordinate? = nil,
        attitude: CaptureAttitude? = nil,
        capturedAt: Date = .now
    ) async throws(SeriesLibraryError) -> Series? {
        await requestPhotoAccessIfNeeded()
        // A series can switch off locations; then the place is not stored anywhere.
        var location = location
        if case .series(let series) = destination, !series.recordsLocation {
            location = nil
        }
        let assetIdentifier: String
        do {
            assetIdentifier = try await photoLibrary.savePhoto(photo.data, location: location)
        } catch {
            throw SeriesLibraryError(error)
        }
        let recent = RecentPhoto(
            assetIdentifier: assetIdentifier,
            capturedAt: capturedAt,
            zoomFactor: photo.zoomFactor,
            location: location,
            attitude: attitude
        )
        recentPhotos = Array(([recent] + recentPhotos).prefix(Self.recentPhotoLimit))
        return try await add(recent, to: destination)
    }

    /// Adds a photo taken earlier to a series, for example from the last-photo viewer.
    /// - Returns: The series the photo was added to; `nil` for ``PhotoDestination/libraryOnly``.
    @discardableResult
    func add(_ photo: RecentPhoto, to destination: PhotoDestination) async throws(SeriesLibraryError) -> Series? {
        let target: Series
        switch destination {
        case .libraryOnly:
            return nil
        case .series(let series):
            target = series
        case .newSeries(let name):
            target = try await createSeries(named: name)
        }
        guard !(target.photos ?? []).contains(where: { $0.assetIdentifier == photo.assetIdentifier }) else {
            return target
        }
        let location = target.recordsLocation ? photo.location : nil
        let seriesPhoto = SeriesPhoto(
            assetIdentifier: photo.assetIdentifier,
            capturedAt: photo.capturedAt,
            zoomFactor: photo.zoomFactor,
            location: location,
            attitude: photo.attitude
        )
        try await add(seriesPhoto, to: target)
        return target
    }

    /// The photos taken with Pentimo that are still in the photo library, oldest first.
    func availableRecentPhotos() -> [RecentPhoto] {
        recentPhotos.filter { photoLibrary.assetExists($0.assetIdentifier) }.reversed()
    }

    /// How the iPhone was held when a photo was taken with Pentimo, if known.
    func attitude(for assetIdentifier: String) -> CaptureAttitude? {
        if let recent = recentPhotos.first(where: { $0.assetIdentifier == assetIdentifier }), let attitude = recent.attitude {
            return attitude
        }
        return series.lazy
            .flatMap { $0.photos ?? [] }
            .first { $0.assetIdentifier == assetIdentifier && $0.attitude != nil }?
            .attitude
    }

    /// The series a photo belongs to, if any. A photo can belong to several series.
    func series(containing assetIdentifier: String) -> [Series] {
        series.filter { ($0.photos ?? []).contains { $0.assetIdentifier == assetIdentifier } }
    }

    /// Removes a photo from a series and its album; the photo stays in the photo library.
    func remove(_ photo: SeriesPhoto, from series: Series) async throws(SeriesLibraryError) {
        if let album = series.albumIdentifier {
            do {
                try await photoLibrary.removeAssets([photo.assetIdentifier], fromAlbum: album)
            } catch {
                throw SeriesLibraryError(error)
            }
        }
        store.delete(photo)
        try save()
    }

    /// Loads the image of a photo, scaled to fit `targetSize` (in pixels).
    func image(for assetIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await photoLibrary.image(for: assetIdentifier, targetSize: targetSize)
    }

    /// Reads technical details (lens, exposure, resolution …) of a photo.
    func metadata(for assetIdentifier: String) async -> PhotoMetadata? {
        await photoLibrary.metadata(for: assetIdentifier)
    }

    /// Whether the photo still exists in the photo library.
    func isAvailable(_ photo: SeriesPhoto) -> Bool {
        photoLibrary.assetExists(photo.assetIdentifier)
    }

    // MARK: - Series

    /// Creates a series together with its album.
    func createSeries(named name: String) async throws(SeriesLibraryError) -> Series {
        let name = Self.cleanedName(name)
        await requestPhotoAccessIfNeeded()
        let series = Series(name: name)
        do {
            series.albumIdentifier = try await photoLibrary.createAlbum(named: name)
        } catch {
            throw SeriesLibraryError(error)
        }
        store.insert(series)
        try save()
        return series
    }

    /// Renames a series and its album.
    func rename(_ series: Series, to name: String) async throws(SeriesLibraryError) {
        let name = Self.cleanedName(name)
        if let album = series.albumIdentifier {
            do {
                try await photoLibrary.renameAlbum(album, to: name)
            } catch {
                throw SeriesLibraryError(error)
            }
        }
        series.name = name
        try save()
    }

    /// Deletes a series and its album.
    /// - Parameter deletingPhotos: Also deletes the photos from the photo library (iOS asks to confirm).
    ///   Photos that also belong to another series are kept, so that series stays complete.
    func delete(_ series: Series, deletingPhotos: Bool) async throws(SeriesLibraryError) {
        do {
            if deletingPhotos {
                let elsewhere = Set(self.series.filter { $0 !== series }.flatMap { ($0.photos ?? []).map(\.assetIdentifier) })
                let deletable = series.photosByDate.map(\.assetIdentifier).filter { !elsewhere.contains($0) }
                if !deletable.isEmpty {
                    try await photoLibrary.deleteAssets(deletable)
                }
            }
            if let album = series.albumIdentifier {
                try await photoLibrary.deleteAlbum(album)
            }
        } catch {
            throw SeriesLibraryError(error)
        }
        store.delete(series)
        try save()
    }

    /// Switches storing the location of new photos on or off for a series.
    func setRecordsLocation(_ recordsLocation: Bool, for series: Series) throws(SeriesLibraryError) {
        series.recordsLocation = recordsLocation
        try save()
    }

    /// A name for a new series that is not used yet, such as "Series 3".
    func suggestedName() -> String {
        let existing = Set(series.map(\.name))
        var number = series.count + 1
        while existing.contains(String(localized: "Series \(number)")) {
            number += 1
        }
        return String(localized: "Series \(number)")
    }

    // MARK: - Helpers

    private func add(_ photo: SeriesPhoto, to series: Series) async throws(SeriesLibraryError) {
        if let album = series.albumIdentifier {
            do {
                try await photoLibrary.addAssets([photo.assetIdentifier], toAlbum: album)
            } catch {
                throw SeriesLibraryError(error)
            }
        }
        store.insert(photo, into: series)
        series.zoomFactor = photo.zoomFactor
        try save()
    }

    private func save() throws(SeriesLibraryError) {
        do {
            try store.save()
        } catch {
            throw SeriesLibraryError(error)
        }
        reload()
    }

    private func requestPhotoAccessIfNeeded() async {
        if photoLibrary.authorization == .notDetermined {
            _ = await photoLibrary.requestAuthorization()
        }
    }

    /// Trims whitespace; an empty name becomes "Untitled Series".
    static func cleanedName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Untitled Series") : trimmed
    }

    /// Reads the recent photos; takes over the single last photo stored by earlier versions.
    private static func loadRecentPhotos(from defaults: UserDefaults) -> [RecentPhoto] {
        if let data = defaults.data(forKey: recentPhotosKey),
           let photos = try? JSONDecoder().decode([RecentPhoto].self, from: data) {
            return photos
        }
        if let legacy = defaults.string(forKey: legacyLastPhotoKey) {
            return [RecentPhoto(assetIdentifier: legacy, capturedAt: .now, zoomFactor: nil, location: nil)]
        }
        return []
    }

    private static let recentPhotosKey = "recentPhotos"
    private static let legacyLastPhotoKey = "lastCapturedAssetIdentifier"
    /// How many recent photos are remembered.
    private static let recentPhotoLimit = 200
}
