import UIKit

/// How much of the photo library the app may use.
enum PhotoLibraryAuthorization: Equatable, Sendable {
    /// The user has not been asked yet.
    case notDetermined
    /// Full read and write access.
    case authorized
    /// Access to a user-selected subset of photos only.
    case limited
    /// The user denied access, or it is restricted.
    case denied

    /// Whether photos can be saved.
    var canSave: Bool {
        self == .authorized || self == .limited
    }
}

/// A position on earth, stored with photos.
struct GeoCoordinate: Equatable, Sendable {
    let latitude: Double
    let longitude: Double
}

/// Things that can go wrong with the photo library, each with a message for the user.
enum PhotoLibraryError: Error, Equatable {
    /// The user denied access to the photo library.
    case notAuthorized
    /// Saving or changing photos or albums failed, for example because the device is full.
    case changeFailed
    /// The user declined the system confirmation, for example when asked to delete photos.
    case cancelled

    var message: String {
        switch self {
        case .notAuthorized:
            String(localized: "Pentimo needs access to your photos to save pictures. You can allow it in Settings.")
        case .changeFailed:
            String(localized: "The photo library could not be updated. Check that there is enough free space.")
        case .cancelled:
            // Not shown: the user cancelled on purpose.
            ""
        }
    }
}

/// Access to the system photo library.
///
/// Photos always live in the photo library; Pentimo only stores their asset identifiers.
/// Each series gets an album of the same name.
protocol PhotoLibraryService: AnyObject {
    /// The current photo library permission for reading and writing.
    var authorization: PhotoLibraryAuthorization { get }

    /// Asks the user for read and write access if not decided yet.
    /// - Returns: The permission after the request.
    func requestAuthorization() async -> PhotoLibraryAuthorization

    /// Saves an encoded photo to the library.
    /// - Returns: The local identifier of the new asset.
    func savePhoto(_ data: Data, location: GeoCoordinate?) async throws(PhotoLibraryError) -> String

    /// Creates an album.
    /// - Returns: The local identifier of the new album.
    func createAlbum(named name: String) async throws(PhotoLibraryError) -> String

    /// Renames an album. Does nothing if the album no longer exists.
    func renameAlbum(_ albumIdentifier: String, to name: String) async throws(PhotoLibraryError)

    /// Deletes an album; the photos in it stay in the library. Does nothing if it no longer exists.
    func deleteAlbum(_ albumIdentifier: String) async throws(PhotoLibraryError)

    /// Adds photos to an album. Does nothing if the album no longer exists.
    func addAssets(_ assetIdentifiers: [String], toAlbum albumIdentifier: String) async throws(PhotoLibraryError)

    /// Removes photos from an album without deleting them.
    func removeAssets(_ assetIdentifiers: [String], fromAlbum albumIdentifier: String) async throws(PhotoLibraryError)

    /// Deletes photos from the library. iOS asks the user to confirm.
    func deleteAssets(_ assetIdentifiers: [String]) async throws(PhotoLibraryError)

    /// Whether a photo still exists in the library (it may have been deleted in the Photos app).
    func assetExists(_ assetIdentifier: String) -> Bool

    /// Which of the given photos still exist in the library, looked up in one go.
    func existingAssets(among assetIdentifiers: [String]) -> Set<String>

    /// Calls `handler` on the main actor whenever the photo library changes, for example when photos
    /// are deleted in the Photos app. Replaces an earlier handler.
    func observeChanges(_ handler: @escaping @MainActor () -> Void)

    /// Loads a photo, scaled to fit `targetSize` (in pixels).
    /// - Returns: `nil` if the photo no longer exists or cannot be loaded.
    func image(for assetIdentifier: String, targetSize: CGSize) async -> UIImage?

    /// Reads technical details (lens, exposure, resolution …) of a photo.
    /// - Returns: `nil` if the photo no longer exists or cannot be read.
    func metadata(for assetIdentifier: String) async -> PhotoMetadata?
}
