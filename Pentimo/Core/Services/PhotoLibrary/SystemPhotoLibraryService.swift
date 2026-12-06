import CoreLocation
@preconcurrency import Photos
import UIKit

/// ``PhotoLibraryService`` backed by PhotoKit.
final class SystemPhotoLibraryService: PhotoLibraryService {
    private let library = PHPhotoLibrary.shared()
    private var changeObserver: LibraryChangeObserver?

    var authorization: PhotoLibraryAuthorization {
        Self.map(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestAuthorization() async -> PhotoLibraryAuthorization {
        Self.map(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
    }

    func savePhoto(_ data: Data, location: GeoCoordinate?) async throws(PhotoLibraryError) -> String {
        try ensureAuthorized()
        let clLocation = location.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        return try await performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, data: data, options: nil)
            request.location = clLocation
            return request.placeholderForCreatedAsset?.localIdentifier
        }
    }

    func createAlbum(named name: String) async throws(PhotoLibraryError) -> String {
        try ensureAuthorized()
        return try await performChanges {
            PHAssetCollectionChangeRequest
                .creationRequestForAssetCollection(withTitle: name)
                .placeholderForCreatedAssetCollection.localIdentifier
        }
    }

    func renameAlbum(_ albumIdentifier: String, to name: String) async throws(PhotoLibraryError) {
        guard let album = fetchAlbum(albumIdentifier) else { return }
        try await performChanges {
            PHAssetCollectionChangeRequest(for: album)?.title = name
        }
    }

    func deleteAlbum(_ albumIdentifier: String) async throws(PhotoLibraryError) {
        guard let album = fetchAlbum(albumIdentifier) else { return }
        try await performChanges {
            PHAssetCollectionChangeRequest.deleteAssetCollections([album] as NSArray)
        }
    }

    func addAssets(_ assetIdentifiers: [String], toAlbum albumIdentifier: String) async throws(PhotoLibraryError) {
        guard let album = fetchAlbum(albumIdentifier) else { return }
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: assetIdentifiers, options: nil)
        try await performChanges {
            PHAssetCollectionChangeRequest(for: album)?.addAssets(assets)
        }
    }

    func removeAssets(_ assetIdentifiers: [String], fromAlbum albumIdentifier: String) async throws(PhotoLibraryError) {
        guard let album = fetchAlbum(albumIdentifier) else { return }
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: assetIdentifiers, options: nil)
        try await performChanges {
            PHAssetCollectionChangeRequest(for: album)?.removeAssets(assets)
        }
    }

    func deleteAssets(_ assetIdentifiers: [String]) async throws(PhotoLibraryError) {
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: assetIdentifiers, options: nil)
        guard assets.firstObject != nil else { return }
        try await performChanges {
            PHAssetChangeRequest.deleteAssets(assets)
        }
    }

    func assetExists(_ assetIdentifier: String) -> Bool {
        PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil).firstObject != nil
    }

    func existingAssets(among assetIdentifiers: [String]) -> Set<String> {
        guard !assetIdentifiers.isEmpty else { return [] }
        var existing = Set<String>()
        PHAsset.fetchAssets(withLocalIdentifiers: assetIdentifiers, options: nil).enumerateObjects { asset, _, _ in
            existing.insert(asset.localIdentifier)
        }
        return existing
    }

    func observeChanges(_ handler: @escaping @MainActor () -> Void) {
        if let changeObserver {
            library.unregisterChangeObserver(changeObserver)
        }
        let observer = LibraryChangeObserver(handler: handler)
        library.register(observer)
        changeObserver = observer
    }

    func image(for assetIdentifier: String, targetSize: CGSize) async -> UIImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil).firstObject else {
            return nil
        }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .fast
        return await withCheckedContinuation { continuation in
            // With `.highQualityFormat` the handler is called exactly once.
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    func metadata(for assetIdentifier: String) async -> PhotoMetadata? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetIdentifier], options: nil).firstObject else {
            return nil
        }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.version = .current
        let data: Data? = await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
        var metadata = data.flatMap(PhotoMetadata.read(from:)) ?? PhotoMetadata()
        metadata.pixelWidth = metadata.pixelWidth ?? asset.pixelWidth
        metadata.pixelHeight = metadata.pixelHeight ?? asset.pixelHeight
        return metadata
    }

    // MARK: - Helpers

    private func ensureAuthorized() throws(PhotoLibraryError) {
        guard authorization.canSave else { throw .notAuthorized }
    }

    private func fetchAlbum(_ identifier: String) -> PHAssetCollection? {
        PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [identifier], options: nil).firstObject
    }

    /// Runs a change block and returns the identifier it produced.
    private func performChanges(_ changes: @escaping @Sendable () -> String?) async throws(PhotoLibraryError) -> String {
        let box = IdentifierBox()
        do {
            try await library.performChanges(Self.changeBlock(storingResultOf: changes, in: box))
        } catch {
            throw Self.map(error)
        }
        guard let identifier = box.value else { throw .changeFailed }
        return identifier
    }

    /// Runs a change block that produces no identifier.
    private func performChanges(_ changes: @escaping @Sendable () -> Void) async throws(PhotoLibraryError) {
        do {
            try await library.performChanges(changes)
        } catch {
            throw Self.map(error)
        }
    }

    /// Tells a declined system confirmation (such as "Delete 3 photos?") apart from a real failure.
    static func map(_ error: any Error) -> PhotoLibraryError {
        if let error = error as? PHPhotosError, error.code == .userCancelled {
            return .cancelled
        }
        return .changeFailed
    }

    /// Wraps a change block so that its result ends up in `box`.
    ///
    /// PhotoKit runs change blocks on a background queue. The module isolates code to the main
    /// actor by default, so a closure written inline in a method would be main-actor isolated and
    /// trap as soon as PhotoKit calls it. Creating the block in a `nonisolated` function keeps it
    /// free of any actor.
    nonisolated static func changeBlock(
        storingResultOf changes: @escaping @Sendable () -> String?,
        in box: IdentifierBox
    ) -> @Sendable () -> Void {
        { box.value = changes() }
    }

    private static func map(_ status: PHAuthorizationStatus) -> PhotoLibraryAuthorization {
        switch status {
        case .authorized:
            .authorized
        case .limited:
            .limited
        case .notDetermined:
            .notDetermined
        case .denied, .restricted:
            .denied
        @unknown default:
            .denied
        }
    }
}

/// Carries a value out of a PhotoKit change block, which runs on a background queue
/// and finishes before `performChanges` returns.
nonisolated final class IdentifierBox: @unchecked Sendable {
    var value: String?
}

/// Receives PhotoKit's change notifications, which arrive on a background queue, and forwards them
/// to the main actor.
nonisolated private final class LibraryChangeObserver: NSObject, PHPhotoLibraryChangeObserver, Sendable {
    private let handler: @MainActor () -> Void

    init(handler: @escaping @MainActor () -> Void) {
        self.handler = handler
    }

    func photoLibraryDidChange(_ changeInstance: PHChange) {
        let handler = handler
        Task { @MainActor in handler() }
    }
}
