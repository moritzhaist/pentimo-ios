import UIKit

/// A ``PhotoLibraryService`` that keeps photos and albums in memory.
///
/// Used by SwiftUI previews and UI tests, so they neither touch the real photo library
/// nor trigger permission prompts.
final class InMemoryPhotoLibraryService: PhotoLibraryService {
    private(set) var photos: [String: Data] = [:]
    private(set) var albums: [String: (name: String, assets: [String])] = [:]
    private var nextID = 0

    var authorization: PhotoLibraryAuthorization = .authorized
    /// Makes `deleteAssets` fail, for example with ``PhotoLibraryError/cancelled`` as when the user declines.
    var deleteAssetsError: PhotoLibraryError?

    func requestAuthorization() async -> PhotoLibraryAuthorization {
        authorization
    }

    func savePhoto(_ data: Data, location: GeoCoordinate?) async throws(PhotoLibraryError) -> String {
        guard authorization.canSave else { throw .notAuthorized }
        // Like PhotoKit, let other work run meanwhile, so tests see the same interleaving.
        await Task.yield()
        let identifier = makeID(prefix: "photo")
        photos[identifier] = data
        return identifier
    }

    func createAlbum(named name: String) async throws(PhotoLibraryError) -> String {
        await Task.yield()
        let identifier = makeID(prefix: "album")
        albums[identifier] = (name, [])
        return identifier
    }

    func renameAlbum(_ albumIdentifier: String, to name: String) async throws(PhotoLibraryError) {
        albums[albumIdentifier]?.name = name
    }

    func deleteAlbum(_ albumIdentifier: String) async throws(PhotoLibraryError) {
        albums[albumIdentifier] = nil
    }

    func addAssets(_ assetIdentifiers: [String], toAlbum albumIdentifier: String) async throws(PhotoLibraryError) {
        albums[albumIdentifier]?.assets.append(contentsOf: assetIdentifiers)
    }

    func removeAssets(_ assetIdentifiers: [String], fromAlbum albumIdentifier: String) async throws(PhotoLibraryError) {
        albums[albumIdentifier]?.assets.removeAll { assetIdentifiers.contains($0) }
    }

    func deleteAssets(_ assetIdentifiers: [String]) async throws(PhotoLibraryError) {
        if let deleteAssetsError { throw deleteAssetsError }
        for identifier in assetIdentifiers {
            photos[identifier] = nil
        }
    }

    func assetExists(_ assetIdentifier: String) -> Bool {
        photos[assetIdentifier] != nil
    }

    func image(for assetIdentifier: String, targetSize: CGSize) async -> UIImage? {
        photos[assetIdentifier].flatMap(UIImage.init(data:))
    }

    func metadata(for assetIdentifier: String) async -> PhotoMetadata? {
        photos[assetIdentifier].flatMap(PhotoMetadata.read(from:))
    }

    private func makeID(prefix: String) -> String {
        nextID += 1
        return "\(prefix)-\(nextID)"
    }
}

/// The in-memory library under the name used in SwiftUI previews.
typealias PreviewPhotoLibraryService = InMemoryPhotoLibraryService
